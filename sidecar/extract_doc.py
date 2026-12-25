from __future__ import annotations

import argparse
import ctypes
import hmac
import json
import math
import os
import re
import socket
import sqlite3
import struct
import sys
import threading
import time
import zlib
from collections import OrderedDict
from pathlib import Path
from typing import Any

MAX_PDF_PAGES = 500
MAX_SECTIONS = 500
MAX_SHEETS = 100
MAX_SHEET_ROWS = 500
MAX_SLIDES = 500
PREVIEW_MAX_CHARS = 160
FALLBACK_BLOCKS_PER_SECTION = 8
DEFAULT_RENDER_MAX_SIDE = 1600
MIN_RENDER_MAX_SIDE = 64
MAX_RENDER_SCALE = 2.5
DEFAULT_MAX_CHARS = 12000
PDF_IN_MEMORY_MAX_BYTES = 64 * 1024 * 1024
DAEMON_MAX_OPEN_DOCS = 4
DAEMON_DEFAULT_IDLE_TIMEOUT = 180.0
DAEMON_MAX_REQUEST_BYTES = 16 * 1024 * 1024
WIN_SYNCHRONIZE = 0x00100000
WIN_WAIT_OBJECT_0 = 0x00000000
WIN_ERROR_INVALID_PARAMETER = 87

FORMAT_INFO: dict[str, tuple[str, str]] = {
    ".pdf": ("pdf", "page"),
    ".docx": ("docx", "section"),
    ".xlsx": ("xlsx", "sheet"),
    ".xlsm": ("xlsx", "sheet"),
    ".pptx": ("pptx", "slide"),
}

LEGACY_OFFICE_HINTS: dict[str, str] = {
    ".doc": ".docx",
    ".xls": ".xlsx",
    ".ppt": ".pptx",
}

_FTS_TOKEN_RE = re.compile(r"[^\s\"'`()\[\]{}:;,!?/\\|&*+~^<>]+", re.UNICODE)


class SidecarError(Exception):
    def __init__(
        self,
        error_code: str,
        error_message: str,
        fmt: str = "",
        locator_kind: str = "",
        warnings: list[str] | None = None,
    ) -> None:
        super().__init__(error_message)
        self.error_code = error_code
        self.error_message = error_message
        self.fmt = fmt
        self.locator_kind = locator_kind
        self.warnings = list(warnings) if warnings else []


def _base_payload(
    *,
    ok: bool,
    error_code: str = "",
    error_message: str = "",
    fmt: str = "",
    title: str = "",
    locator_kind: str = "",
    item_count: int = 0,
    warnings: list[str] | None = None,
) -> dict[str, Any]:
    return {
        "ok": ok,
        "error_code": error_code,
        "error_message": error_message,
        "format": fmt,
        "title": title,
        "locator_kind": locator_kind,
        "item_count": item_count,
        "warnings": list(warnings) if warnings else [],
    }


def _make_preview(text: str, limit: int = PREVIEW_MAX_CHARS) -> str:
    collapsed = " ".join(text.split())
    if len(collapsed) <= limit:
        return collapsed
    return collapsed[: max(limit - 3, 1)].rstrip() + "..."


def _apply_max_chars(content: str, max_chars: int) -> tuple[str, bool]:
    if max_chars > 0 and len(content) > max_chars:
        return content[:max_chars], True
    return content, False


def _norm_cache_key(file_path: Path) -> str:
    return os.path.normcase(os.path.abspath(str(file_path)))


def _stat_signature(file_path: Path) -> tuple[int, int]:
    try:
        st = file_path.stat()
    except OSError as exc:
        raise SidecarError(
            "FILE_NOT_FOUND",
            f"Arquivo não encontrado ou inacessível: {file_path} ({exc})",
        ) from exc
    return (st.st_mtime_ns, st.st_size)


def _resolve_document_meta(file_path: Path) -> tuple[str, str]:
    ext = file_path.suffix.lower()
    if ext in LEGACY_OFFICE_HINTS:
        modern = LEGACY_OFFICE_HINTS[ext]
        raise SidecarError(
            "UNSUPPORTED_FORMAT",
            f"Formato legado '{ext}' não é suportado. Converta o arquivo para '{modern}'.",
        )
    if ext not in FORMAT_INFO:
        label = ext if ext else "(sem extensão)"
        raise SidecarError(
            "UNSUPPORTED_FORMAT",
            f"Formato '{label}' não é suportado pelo sidecar (aceitos: .pdf, .docx, .xlsx, .xlsm, .pptx).",
        )
    if not file_path.exists() or not file_path.is_file():
        raise SidecarError(
            "FILE_NOT_FOUND",
            f"Arquivo não encontrado: {file_path}",
            fmt=FORMAT_INFO[ext][0],
            locator_kind=FORMAT_INFO[ext][1],
        )
    return FORMAT_INFO[ext]


def _parse_positive_index(locator: str, prefix: str, fmt: str, locator_kind: str) -> int:
    expected_prefix = f"{prefix}:"
    if not locator.startswith(expected_prefix):
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Locator inválido '{locator}' (esperado '{expected_prefix}<numero>').",
            fmt=fmt,
            locator_kind=locator_kind,
        )
    token = locator[len(expected_prefix) :].strip()
    if not token.isdigit():
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Índice inválido no locator '{locator}'.",
            fmt=fmt,
            locator_kind=locator_kind,
        )
    index = int(token)
    if index < 1:
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Índice fora do intervalo no locator '{locator}'.",
            fmt=fmt,
            locator_kind=locator_kind,
        )
    return index


# --- PNG stdlib encoder (zero Pillow) ---


def _png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(chunk_type)
    crc = zlib.crc32(data, crc) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def _encode_png_rgba(width: int, height: int, rgba_bytes: bytes) -> bytes:
    row_bytes = width * 4
    expected = row_bytes * height
    if len(rgba_bytes) != expected:
        raise ValueError(
            f"Buffer RGBA inválido: recebido {len(rgba_bytes)} bytes, esperado {expected}."
        )
    mv = memoryview(rgba_bytes)
    scanlines = bytearray((row_bytes + 1) * height)
    dst_step = row_bytes + 1
    for y in range(height):
        dst_off = y * dst_step
        scanlines[dst_off] = 0
        src_off = y * row_bytes
        scanlines[dst_off + 1 : dst_off + dst_step] = mv[src_off : src_off + row_bytes]
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(scanlines), level=1)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", idat)
        + _png_chunk(b"IEND", b"")
    )


# --- PDF (pypdfium2 unificado — zero pypdf / zero Pillow) ---


def _import_pypdfium2() -> tuple[Any, Any]:
    try:
        import pypdfium2 as pdfium
        import pypdfium2.raw as pdfium_c
    except ImportError as exc:
        raise SidecarError(
            "MISSING_DEPENDENCY",
            "Dependência Python ausente: pypdfium2. Instale via sidecar/requirements.txt.",
            fmt="pdf",
            locator_kind="page",
        ) from exc
    return pdfium, pdfium_c


def _open_pdf_doc(
    file_path: Path,
    in_memory_max_bytes: int = PDF_IN_MEMORY_MAX_BYTES,
) -> tuple[Any, bytes | None]:
    pdfium, _ = _import_pypdfium2()
    raw_bytes: bytes | None = None
    try:
        file_size = file_path.stat().st_size
        if file_size <= in_memory_max_bytes:
            raw_bytes = file_path.read_bytes()
            pdf_doc = pdfium.PdfDocument(raw_bytes)
        else:
            pdf_doc = pdfium.PdfDocument(str(file_path))
    except Exception as exc:
        if "password" in str(exc).lower():
            raise SidecarError(
                "ENCRYPTED_PDF",
                f"PDF protegido por senha/criptografia não suportado: {file_path.name}",
                fmt="pdf",
                locator_kind="page",
            ) from exc
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao abrir PDF '{file_path.name}': {exc}",
            fmt="pdf",
            locator_kind="page",
        ) from exc
    return pdf_doc, raw_bytes


def _extract_pdf_page_text(pdf_doc: Any, page_idx: int) -> str:
    page: Any = None
    textpage: Any = None
    try:
        page = pdf_doc[page_idx]
        textpage = page.get_textpage()
        return (textpage.get_text_range() or "").strip()
    finally:
        if textpage is not None:
            try:
                textpage.close()
            except Exception:
                pass
        if page is not None:
            try:
                page.close()
            except Exception:
                pass


def _render_pdf_page_rgba(
    pdf_doc: Any,
    page_idx: int,
    max_side: int = DEFAULT_RENDER_MAX_SIDE,
) -> tuple[int, int, bytes]:
    _, pdfium_c = _import_pypdfium2()
    page: Any = None
    bitmap: Any = None
    try:
        page = pdf_doc[page_idx]
        width_pt, height_pt = page.get_size()
        w_pt = max(float(width_pt), 1.0)
        h_pt = max(float(height_pt), 1.0)
        max_dim_pt = max(w_pt, h_pt, 1.0)
        safe_max_side = max(int(max_side), MIN_RENDER_MAX_SIDE)
        scale = min(float(safe_max_side) / max_dim_pt, MAX_RENDER_SCALE)

        # Ajusta scale caso math.ceil() ultrapasse safe_max_side em 1 px.
        est_w = math.ceil(w_pt * scale)
        est_h = math.ceil(h_pt * scale)
        if est_w > safe_max_side or est_h > safe_max_side:
            tight_factor = min(
                float(safe_max_side) / max(float(est_w), 1.0),
                float(safe_max_side) / max(float(est_h), 1.0),
            )
            scale = max(scale * tight_factor * 0.999, 0.01)

        bitmap = page.render(
            scale=scale,
            rotation=0,
            rev_byteorder=True,
            force_bitmap_format=pdfium_c.FPDFBitmap_BGRA,
        )
        out_w = int(bitmap.width)
        out_h = int(bitmap.height)
        stride = int(bitmap.stride)
        row_bytes = out_w * 4
        raw = bytes(bitmap.buffer)
        if stride == row_bytes and len(raw) == row_bytes * out_h:
            return out_w, out_h, raw

        packed = bytearray(row_bytes * out_h)
        mv = memoryview(raw)
        for y in range(out_h):
            src_off = y * stride
            dst_off = y * row_bytes
            packed[dst_off : dst_off + row_bytes] = mv[src_off : src_off + row_bytes]
        return out_w, out_h, bytes(packed)
    finally:
        if bitmap is not None:
            try:
                bitmap.close()
            except Exception:
                pass
        if page is not None:
            try:
                page.close()
            except Exception:
                pass


def _inspect_pdf(file_path: Path, cached_doc: Any = None) -> dict[str, Any]:
    pdf_doc: Any = cached_doc
    raw_bytes: bytes | None = None
    owns_doc = cached_doc is None
    if owns_doc:
        pdf_doc, raw_bytes = _open_pdf_doc(file_path)

    warnings: list[str] = []
    items: list[dict[str, Any]] = []
    try:
        try:
            total_pages = len(pdf_doc)
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao ler contagem de páginas de '{file_path.name}': {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc

        capped_pages = min(total_pages, MAX_PDF_PAGES)
        if total_pages > MAX_PDF_PAGES:
            warnings.append(
                f"PDF possui {total_pages} páginas; indexação limitada às primeiras {MAX_PDF_PAGES}."
            )

        for idx in range(capped_pages):
            page_num = idx + 1
            try:
                text = _extract_pdf_page_text(pdf_doc, idx)
            except Exception as exc:
                text = ""
                warnings.append(f"Falha ao extrair texto da página {page_num}: {exc}")

            page_meta: dict[str, Any] = {"page": page_num, "char_count": len(text)}
            if not text:
                warnings.append(
                    f"EMPTY_SCANNED_PAGE: página {page_num} sem texto extraível (possível página escaneada)."
                )
                page_meta["empty_scanned_page"] = True

            items.append(
                {
                    "locator": f"page:{page_num}",
                    "title": f"Página {page_num}",
                    "tags": ["pdf"],
                    "preview": _make_preview(text),
                    "meta": page_meta,
                }
            )
    finally:
        if owns_doc and pdf_doc is not None:
            try:
                pdf_doc.close()
            except Exception:
                pass
        _ = raw_bytes

    payload = _base_payload(
        ok=True,
        fmt="pdf",
        title=file_path.stem,
        locator_kind="page",
        item_count=len(items),
        warnings=warnings,
    )
    payload["items"] = items
    return payload


def _inspect_pdf_fast_counts(file_path: Path, cached_doc: Any = None) -> dict[str, Any]:
    """Conta páginas de PDF em lote sem extrair texto nem renderizar imagens."""
    pdf_doc: Any = cached_doc
    raw_bytes: bytes | None = None
    owns_doc = cached_doc is None
    if owns_doc:
        pdf_doc, raw_bytes = _open_pdf_doc(file_path)

    warnings: list[str] = []
    try:
        try:
            total_pages = len(pdf_doc)
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao contar páginas de '{file_path.name}': {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc

        capped_pages = min(total_pages, MAX_PDF_PAGES)
        if total_pages > MAX_PDF_PAGES:
            warnings.append(
                f"PDF possui {total_pages} páginas; indexação limitada às primeiras {MAX_PDF_PAGES}."
            )
    finally:
        if owns_doc and pdf_doc is not None:
            try:
                pdf_doc.close()
            except Exception:
                pass
        _ = raw_bytes

    payload = _base_payload(
        ok=True,
        fmt="pdf",
        title=file_path.stem,
        locator_kind="page",
        item_count=capped_pages,
        warnings=warnings,
    )
    payload["page_count"] = capped_pages
    payload["total_pages"] = total_pages
    payload["items"] = []
    return payload


def _read_pdf(
    file_path: Path,
    locator: str,
    max_chars: int,
    cached_doc: Any = None,
) -> dict[str, Any]:
    page_num = _parse_positive_index(locator, "page", "pdf", "page")
    pdf_doc: Any = cached_doc
    raw_bytes: bytes | None = None
    owns_doc = cached_doc is None
    if owns_doc:
        pdf_doc, raw_bytes = _open_pdf_doc(file_path)

    warnings: list[str] = []
    try:
        try:
            total_pages = len(pdf_doc)
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao ler estrutura de '{file_path.name}': {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc

        if page_num > total_pages:
            raise SidecarError(
                "LOCATOR_NOT_FOUND",
                f"Página {page_num} inexistente (documento possui {total_pages} páginas).",
                fmt="pdf",
                locator_kind="page",
            )

        try:
            raw_text = _extract_pdf_page_text(pdf_doc, page_num - 1)
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao extrair texto da página {page_num}: {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc
    finally:
        if owns_doc and pdf_doc is not None:
            try:
                pdf_doc.close()
            except Exception:
                pass
        _ = raw_bytes

    meta: dict[str, Any] = {
        "page": page_num,
        "total_pages": total_pages,
        "empty_scanned_page": not bool(raw_text),
    }
    if not raw_text:
        warnings.append(
            f"EMPTY_SCANNED_PAGE: página {page_num} sem texto extraível (possível página escaneada sem OCR)."
        )

    content, truncated = _apply_max_chars(raw_text, max_chars)
    payload = _base_payload(
        ok=True,
        fmt="pdf",
        title=f"Página {page_num}",
        locator_kind="page",
        item_count=total_pages,
        warnings=warnings,
    )
    payload.update(
        {
            "locator": f"page:{page_num}",
            "content": content,
            "truncated": truncated,
            "meta": meta,
        }
    )
    return payload


def _render_pdf(
    file_path: Path,
    locator: str,
    out_png: Path,
    max_side: int = DEFAULT_RENDER_MAX_SIDE,
    cached_doc: Any = None,
) -> dict[str, Any]:
    ext = file_path.suffix.lower()
    if ext != ".pdf":
        label = ext if ext else "(sem extensão)"
        raise SidecarError(
            "UNSUPPORTED_FORMAT",
            f"Renderização em imagem suporta apenas .pdf, recebido '{label}'.",
        )
    if not file_path.exists() or not file_path.is_file():
        raise SidecarError(
            "FILE_NOT_FOUND",
            f"Arquivo PDF não encontrado: {file_path}",
            fmt="pdf",
            locator_kind="page",
        )

    page_num = _parse_positive_index(locator, "page", "pdf", "page")
    if not str(out_png).strip():
        raise SidecarError(
            "INVALID_OUTPUT_PATH",
            "Caminho --out-png vazio.",
            fmt="pdf",
            locator_kind="page",
        )

    try:
        out_png.parent.mkdir(parents=True, exist_ok=True)
    except OSError as exc:
        raise SidecarError(
            "INVALID_OUTPUT_PATH",
            f"Diretório de saída inválido para PNG '{out_png}': {exc}",
            fmt="pdf",
            locator_kind="page",
        ) from exc

    pdf_doc: Any = cached_doc
    raw_bytes: bytes | None = None
    owns_doc = cached_doc is None
    if owns_doc:
        pdf_doc, raw_bytes = _open_pdf_doc(file_path)

    try:
        try:
            total_pages = len(pdf_doc)
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao ler PDF '{file_path.name}' para renderização: {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc

        if page_num > total_pages:
            raise SidecarError(
                "LOCATOR_NOT_FOUND",
                f"Página {page_num} inexistente (documento possui {total_pages} páginas).",
                fmt="pdf",
                locator_kind="page",
            )

        try:
            out_width, out_height, rgba_bytes = _render_pdf_page_rgba(
                pdf_doc, page_num - 1, max_side
            )
            png_bytes = _encode_png_rgba(out_width, out_height, rgba_bytes)
            out_png.write_bytes(png_bytes)
        except SidecarError:
            raise
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao renderizar página {page_num} de '{file_path.name}': {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc
    finally:
        if owns_doc and pdf_doc is not None:
            try:
                pdf_doc.close()
            except Exception:
                pass
        _ = raw_bytes

    payload = _base_payload(
        ok=True,
        fmt="pdf",
        title=f"Página {page_num}",
        locator_kind="page",
        item_count=total_pages,
        warnings=[],
    )
    payload.update(
        {
            "locator": f"page:{page_num}",
            "png_path": str(out_png),
            "width": int(out_width),
            "height": int(out_height),
        }
    )
    return payload


def _read_or_render_pdf_page_unified(
    file_path: Path,
    page_num: int,
    *,
    prefer_image: bool = False,
    allow_auto_image_fallback: bool = True,
    max_side: int = DEFAULT_RENDER_MAX_SIDE,
    max_chars: int = DEFAULT_MAX_CHARS,
    raw_rgba: bool = True,
    cached_doc: Any = None,
) -> tuple[dict[str, Any], bytes]:
    ext = file_path.suffix.lower()
    if ext != ".pdf":
        label = ext if ext else "(sem extensão)"
        raise SidecarError(
            "UNSUPPORTED_FORMAT",
            f"pdf_page suporta apenas .pdf, recebido '{label}'.",
        )
    if not file_path.exists() or not file_path.is_file():
        raise SidecarError(
            "FILE_NOT_FOUND",
            f"Arquivo PDF não encontrado: {file_path}",
            fmt="pdf",
            locator_kind="page",
        )
    if page_num < 1:
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Página inválida: {page_num}.",
            fmt="pdf",
            locator_kind="page",
        )

    pdf_doc: Any = cached_doc
    raw_bytes: bytes | None = None
    owns_doc = cached_doc is None
    if owns_doc:
        pdf_doc, raw_bytes = _open_pdf_doc(file_path)

    try:
        try:
            total_pages = len(pdf_doc)
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao ler PDF '{file_path.name}': {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc

        if page_num > total_pages:
            raise SidecarError(
                "LOCATOR_NOT_FOUND",
                f"Página {page_num} inexistente (documento possui {total_pages} páginas).",
                fmt="pdf",
                locator_kind="page",
            )

        auto_scanned = False
        extracted_text = ""
        warnings: list[str] = []

        if not prefer_image:
            try:
                extracted_text = _extract_pdf_page_text(pdf_doc, page_num - 1)
            except Exception as exc:
                raise SidecarError(
                    "PARSE_ERROR",
                    f"Falha ao extrair texto da página {page_num}: {exc}",
                    fmt="pdf",
                    locator_kind="page",
                ) from exc

            if extracted_text or not allow_auto_image_fallback:
                if not extracted_text:
                    warnings.append(
                        f"EMPTY_SCANNED_PAGE: página {page_num} sem texto extraível (possível página escaneada sem OCR)."
                    )
                content, truncated = _apply_max_chars(extracted_text, max_chars)
                header = _base_payload(
                    ok=True,
                    fmt="pdf",
                    title=f"Página {page_num}",
                    locator_kind="page",
                    item_count=total_pages,
                    warnings=warnings,
                )
                header.update(
                    {
                        "kind": "text",
                        "locator": f"page:{page_num}",
                        "page_count": total_pages,
                        "content": content,
                        "text": content,
                        "truncated": truncated,
                        "auto_scanned": False,
                        "binary_bytes": 0,
                        "meta": {
                            "page": page_num,
                            "total_pages": total_pages,
                            "empty_scanned_page": not bool(extracted_text),
                        },
                    }
                )
                return header, b""
            auto_scanned = True

        try:
            out_w, out_h, rgba_bytes = _render_pdf_page_rgba(
                pdf_doc, page_num - 1, max_side
            )
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao renderizar página {page_num} de '{file_path.name}': {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc

        if raw_rgba:
            header = _base_payload(
                ok=True,
                fmt="pdf",
                title=f"Página {page_num}",
                locator_kind="page",
                item_count=total_pages,
                warnings=[],
            )
            header.update(
                {
                    "kind": "image",
                    "locator": f"page:{page_num}",
                    "page_count": total_pages,
                    "width": int(out_w),
                    "height": int(out_h),
                    "image_format": "rgba8",
                    "auto_scanned": auto_scanned,
                    "binary_bytes": len(rgba_bytes),
                }
            )
            # Campo 'format' é usado por alguns consumidores para o formato do documento ou pixel.
            # Preservamos 'doc_format': 'pdf' e definimos 'format': 'rgba8' conforme contrato do daemon.
            header["doc_format"] = "pdf"
            header["format"] = "rgba8"
            return header, rgba_bytes

        png_bytes = _encode_png_rgba(out_w, out_h, rgba_bytes)
        header = _base_payload(
            ok=True,
            fmt="pdf",
            title=f"Página {page_num}",
            locator_kind="page",
            item_count=total_pages,
            warnings=[],
        )
        header.update(
            {
                "kind": "image",
                "doc_format": "pdf",
                "format": "png",
                "locator": f"page:{page_num}",
                "page_count": total_pages,
                "width": int(out_w),
                "height": int(out_h),
                "auto_scanned": auto_scanned,
                "binary_bytes": len(png_bytes),
            }
        )
        return header, png_bytes
    finally:
        if owns_doc and pdf_doc is not None:
            try:
                pdf_doc.close()
            except Exception:
                pass
        _ = raw_bytes


# --- DOCX (python-docx) ---


def _import_docx_modules() -> tuple[Any, Any, Any, Any, Any]:
    try:
        import docx
        from docx.oxml.table import CT_Tbl
        from docx.oxml.text.paragraph import CT_P
        from docx.table import Table
        from docx.text.paragraph import Paragraph
    except ImportError as exc:
        raise SidecarError(
            "MISSING_DEPENDENCY",
            "Dependência Python ausente: python-docx. Instale via sidecar/requirements.txt.",
            fmt="docx",
            locator_kind="section",
        ) from exc
    return docx, CT_P, CT_Tbl, Paragraph, Table


def _format_docx_table(table: Any) -> str:
    lines: list[str] = []
    for row in table.rows:
        cells = [" ".join(cell.text.split()) for cell in row.cells]
        if any(cells):
            lines.append(" | ".join(cells))
    return "\n".join(lines)


def _is_heading_style(style_name: str) -> bool:
    lowered = style_name.strip().lower()
    return (
        lowered.startswith(("heading", "título", "titulo"))
        or lowered == "title"
    )


def _extract_docx_sections(file_path: Path) -> tuple[list[dict[str, Any]], list[str]]:
    docx, ct_p, ct_tbl, paragraph_cls, table_cls = _import_docx_modules()
    try:
        document = docx.Document(str(file_path))
        blocks: list[tuple[str, str]] = []
        has_headings = False
        for child in document.element.body.iterchildren():
            if isinstance(child, ct_p):
                paragraph = paragraph_cls(child, document)
                text = paragraph.text.strip()
                if not text:
                    continue
                style_name = paragraph.style.name if paragraph.style is not None else ""
                if _is_heading_style(style_name):
                    has_headings = True
                    blocks.append(("heading", text))
                else:
                    blocks.append(("paragraph", text))
            elif isinstance(child, ct_tbl):
                table = table_cls(child, document)
                formatted = _format_docx_table(table)
                if formatted:
                    blocks.append(("table", formatted))
    except SidecarError:
        raise
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao ler DOCX '{file_path.name}': {exc}",
            fmt="docx",
            locator_kind="section",
        ) from exc

    warnings: list[str] = []
    raw_sections: list[dict[str, Any]] = []

    if has_headings:
        current_title = "Introdução"
        current_parts: list[str] = []
        table_count = 0
        for kind, text in blocks:
            if kind == "heading":
                if current_parts:
                    raw_sections.append(
                        {
                            "title": current_title,
                            "content": "\n\n".join(current_parts),
                            "table_count": table_count,
                        }
                    )
                current_title = text
                current_parts = [text]
                table_count = 0
            else:
                if kind == "table":
                    table_count += 1
                current_parts.append(text)
        if current_parts:
            raw_sections.append(
                {
                    "title": current_title,
                    "content": "\n\n".join(current_parts),
                    "table_count": table_count,
                }
            )
    else:
        for start in range(0, len(blocks), FALLBACK_BLOCKS_PER_SECTION):
            chunk = blocks[start : start + FALLBACK_BLOCKS_PER_SECTION]
            sec_num = len(raw_sections) + 1
            parts = [text for _, text in chunk]
            table_count = sum(1 for kind, _ in chunk if kind == "table")
            raw_sections.append(
                {
                    "title": f"Seção {sec_num}",
                    "content": "\n\n".join(parts),
                    "table_count": table_count,
                }
            )

    if len(raw_sections) > MAX_SECTIONS:
        warnings.append(
            f"DOCX possui {len(raw_sections)} seções; limite aplicado de {MAX_SECTIONS}."
        )
        raw_sections = raw_sections[:MAX_SECTIONS]

    if not raw_sections:
        warnings.append("Documento .docx sem texto extraível.")

    return raw_sections, warnings


def _inspect_docx(
    file_path: Path,
    cached_sections: tuple[list[dict[str, Any]], list[str]] | None = None,
) -> dict[str, Any]:
    if cached_sections is not None:
        sections, warnings = cached_sections
    else:
        sections, warnings = _extract_docx_sections(file_path)

    items: list[dict[str, Any]] = []
    for idx, section in enumerate(sections, start=1):
        items.append(
            {
                "locator": f"section:{idx}",
                "title": section["title"],
                "tags": ["docx"],
                "preview": _make_preview(section["content"]),
                "meta": {
                    "section_index": idx,
                    "table_count": section["table_count"],
                    "char_count": len(section["content"]),
                },
            }
        )

    payload = _base_payload(
        ok=True,
        fmt="docx",
        title=file_path.stem,
        locator_kind="section",
        item_count=len(items),
        warnings=warnings,
    )
    payload["items"] = items
    return payload


def _read_docx(
    file_path: Path,
    locator: str,
    max_chars: int,
    cached_sections: tuple[list[dict[str, Any]], list[str]] | None = None,
) -> dict[str, Any]:
    sec_num = _parse_positive_index(locator, "section", "docx", "section")
    if cached_sections is not None:
        sections, warnings = cached_sections
    else:
        sections, warnings = _extract_docx_sections(file_path)

    if sec_num > len(sections):
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Seção {sec_num} inexistente (documento possui {len(sections)} seções).",
            fmt="docx",
            locator_kind="section",
        )

    section = sections[sec_num - 1]
    content, truncated = _apply_max_chars(section["content"], max_chars)
    payload = _base_payload(
        ok=True,
        fmt="docx",
        title=section["title"],
        locator_kind="section",
        item_count=len(sections),
        warnings=warnings,
    )
    payload.update(
        {
            "locator": f"section:{sec_num}",
            "content": content,
            "truncated": truncated,
            "meta": {
                "section_index": sec_num,
                "total_sections": len(sections),
                "table_count": section["table_count"],
            },
        }
    )
    return payload


# --- XLSX / XLSM (openpyxl) ---


def _import_openpyxl() -> Any:
    try:
        import openpyxl
    except ImportError as exc:
        raise SidecarError(
            "MISSING_DEPENDENCY",
            "Dependência Python ausente: openpyxl. Instale via sidecar/requirements.txt.",
            fmt="xlsx",
            locator_kind="sheet",
        ) from exc
    return openpyxl


def _format_excel_row(values: tuple[Any, ...]) -> str:
    cells: list[str] = []
    for val in values:
        if val is None:
            cells.append("")
        else:
            cells.append(" ".join(str(val).split()))
    while cells and cells[-1] == "":
        cells.pop()
    return " | ".join(cells)


def _inspect_xlsx(file_path: Path) -> dict[str, Any]:
    openpyxl = _import_openpyxl()
    try:
        wb = openpyxl.load_workbook(str(file_path), read_only=True, data_only=True)
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao abrir planilha '{file_path.name}': {exc}",
            fmt="xlsx",
            locator_kind="sheet",
        ) from exc

    warnings: list[str] = []
    items: list[dict[str, Any]] = []
    try:
        sheet_names = list(wb.sheetnames)
        if len(sheet_names) > MAX_SHEETS:
            warnings.append(
                f"Planilha possui {len(sheet_names)} abas; indexação limitada às primeiras {MAX_SHEETS}."
            )
            sheet_names = sheet_names[:MAX_SHEETS]

        for name in sheet_names:
            try:
                ws = wb[name]
                preview_lines: list[str] = []
                for row in ws.iter_rows(values_only=True):
                    formatted = _format_excel_row(row)
                    if formatted:
                        preview_lines.append(formatted)
                    if len(preview_lines) >= 4:
                        break
                max_row = ws.max_row or 0
                max_col = ws.max_column or 0
            except Exception as exc:
                warnings.append(f"Falha ao ler prévia da aba '{name}': {exc}")
                preview_lines = []
                max_row = 0
                max_col = 0

            items.append(
                {
                    "locator": f"sheet:{name}",
                    "title": name,
                    "tags": ["xlsx"],
                    "preview": _make_preview(" / ".join(preview_lines)),
                    "meta": {
                        "sheet_name": name,
                        "max_row": max_row,
                        "max_column": max_col,
                    },
                }
            )
    except SidecarError:
        raise
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao inspecionar planilha '{file_path.name}': {exc}",
            fmt="xlsx",
            locator_kind="sheet",
        ) from exc
    finally:
        try:
            wb.close()
        except Exception:
            pass

    payload = _base_payload(
        ok=True,
        fmt="xlsx",
        title=file_path.stem,
        locator_kind="sheet",
        item_count=len(items),
        warnings=warnings,
    )
    payload["items"] = items
    return payload


def _read_xlsx_sheet_data(file_path: Path, sheet_name: str) -> dict[str, Any]:
    openpyxl = _import_openpyxl()
    try:
        wb = openpyxl.load_workbook(str(file_path), read_only=True, data_only=True)
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao abrir planilha '{file_path.name}': {exc}",
            fmt="xlsx",
            locator_kind="sheet",
        ) from exc

    warnings: list[str] = []
    lines: list[str] = []
    row_truncated = False
    total_sheets = 0
    rows_read = 0
    try:
        sheet_names = list(wb.sheetnames)
        total_sheets = len(sheet_names)
        if sheet_name not in sheet_names:
            raise SidecarError(
                "LOCATOR_NOT_FOUND",
                f"Aba '{sheet_name}' não encontrada em '{file_path.name}'.",
                fmt="xlsx",
                locator_kind="sheet",
            )

        ws = wb[sheet_name]
        for row in ws.iter_rows(values_only=True):
            formatted = _format_excel_row(row)
            if not formatted:
                continue
            if rows_read >= MAX_SHEET_ROWS:
                row_truncated = True
                warnings.append(
                    f"Aba '{sheet_name}' excede o limite de {MAX_SHEET_ROWS} linhas não vazias."
                )
                break
            lines.append(formatted)
            rows_read += 1
    except SidecarError:
        raise
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao ler aba '{sheet_name}' em '{file_path.name}': {exc}",
            fmt="xlsx",
            locator_kind="sheet",
        ) from exc
    finally:
        try:
            wb.close()
        except Exception:
            pass

    return {
        "sheet_name": sheet_name,
        "total_sheets": total_sheets,
        "lines": lines,
        "rows_read": rows_read,
        "row_truncated": row_truncated,
        "warnings": warnings,
    }


def _read_xlsx(
    file_path: Path,
    locator: str,
    max_chars: int,
    cached_sheet: dict[str, Any] | None = None,
) -> dict[str, Any]:
    if not locator.startswith("sheet:"):
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Locator inválido '{locator}' (esperado 'sheet:<nome_da_aba>').",
            fmt="xlsx",
            locator_kind="sheet",
        )
    sheet_name = locator[len("sheet:") :]
    if not sheet_name:
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            "Nome da aba vazio no locator.",
            fmt="xlsx",
            locator_kind="sheet",
        )

    sheet_data = (
        cached_sheet
        if cached_sheet is not None
        else _read_xlsx_sheet_data(file_path, sheet_name)
    )
    raw_content = "\n".join(sheet_data["lines"])
    content, char_truncated = _apply_max_chars(raw_content, max_chars)
    payload = _base_payload(
        ok=True,
        fmt="xlsx",
        title=sheet_name,
        locator_kind="sheet",
        item_count=int(sheet_data["total_sheets"]),
        warnings=list(sheet_data["warnings"]),
    )
    payload.update(
        {
            "locator": f"sheet:{sheet_name}",
            "content": content,
            "truncated": bool(sheet_data["row_truncated"]) or char_truncated,
            "meta": {
                "sheet_name": sheet_name,
                "rows_read": int(sheet_data["rows_read"]),
            },
        }
    )
    return payload


# --- PPTX (python-pptx) ---


def _import_pptx() -> tuple[Any, Any]:
    try:
        import pptx
        from pptx.enum.shapes import MSO_SHAPE_TYPE
    except ImportError as exc:
        raise SidecarError(
            "MISSING_DEPENDENCY",
            "Dependência Python ausente: python-pptx. Instale via sidecar/requirements.txt.",
            fmt="pptx",
            locator_kind="slide",
        ) from exc
    return pptx, MSO_SHAPE_TYPE


def _collect_pptx_shapes(
    shapes: Any,
    mso_shape_type: Any,
    parts: list[str],
) -> int:
    table_count = 0
    for shape in shapes:
        shape_type = getattr(shape, "shape_type", None)
        if shape_type == mso_shape_type.GROUP and hasattr(shape, "shapes"):
            table_count += _collect_pptx_shapes(shape.shapes, mso_shape_type, parts)
            continue
        if getattr(shape, "has_text_frame", False):
            paragraphs = [p.text.strip() for p in shape.text_frame.paragraphs if p.text.strip()]
            if paragraphs:
                parts.append("\n".join(paragraphs))
        if getattr(shape, "has_table", False):
            table_count += 1
            table_lines: list[str] = []
            for row in shape.table.rows:
                cells = [" ".join(cell.text.split()) for cell in row.cells]
                if any(cells):
                    table_lines.append(" | ".join(cells))
            if table_lines:
                parts.append("\n".join(table_lines))
    return table_count


def _extract_slide_data(
    slide: Any,
    slide_num: int,
    mso_shape_type: Any,
) -> tuple[str, str, int]:
    slide_title = ""
    if slide.shapes.title is not None and slide.shapes.title.has_text_frame:
        slide_title = " ".join(slide.shapes.title.text.split())
    if not slide_title:
        slide_title = f"Slide {slide_num}"

    parts: list[str] = []
    table_count = _collect_pptx_shapes(slide.shapes, mso_shape_type, parts)
    return slide_title, "\n\n".join(parts), table_count


def _extract_pptx_slides(file_path: Path) -> list[tuple[str, str, int]]:
    pptx, mso_shape_type = _import_pptx()
    try:
        prs = pptx.Presentation(str(file_path))
        slides = list(prs.slides)
        extracted: list[tuple[str, str, int]] = []
        for idx, slide in enumerate(slides, start=1):
            extracted.append(_extract_slide_data(slide, idx, mso_shape_type))
        return extracted
    except SidecarError:
        raise
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao ler apresentação '{file_path.name}': {exc}",
            fmt="pptx",
            locator_kind="slide",
        ) from exc


def _inspect_pptx(
    file_path: Path,
    cached_slides: list[tuple[str, str, int]] | None = None,
) -> dict[str, Any]:
    slides_data = (
        cached_slides if cached_slides is not None else _extract_pptx_slides(file_path)
    )
    warnings: list[str] = []
    total_slides = len(slides_data)
    capped = slides_data[:MAX_SLIDES]
    if total_slides > MAX_SLIDES:
        warnings.append(
            f"Apresentação possui {total_slides} slides; indexação limitada aos primeiros {MAX_SLIDES}."
        )

    items: list[dict[str, Any]] = []
    for idx, (title, content, table_count) in enumerate(capped, start=1):
        items.append(
            {
                "locator": f"slide:{idx}",
                "title": title,
                "tags": ["pptx"],
                "preview": _make_preview(content),
                "meta": {
                    "slide_index": idx,
                    "table_count": table_count,
                    "char_count": len(content),
                },
            }
        )

    payload = _base_payload(
        ok=True,
        fmt="pptx",
        title=file_path.stem,
        locator_kind="slide",
        item_count=len(items),
        warnings=warnings,
    )
    payload["items"] = items
    return payload


def _read_pptx(
    file_path: Path,
    locator: str,
    max_chars: int,
    cached_slides: list[tuple[str, str, int]] | None = None,
) -> dict[str, Any]:
    slide_num = _parse_positive_index(locator, "slide", "pptx", "slide")
    slides_data = (
        cached_slides if cached_slides is not None else _extract_pptx_slides(file_path)
    )
    total_slides = len(slides_data)
    if slide_num > total_slides:
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Slide {slide_num} inexistente (apresentação possui {total_slides} slides).",
            fmt="pptx",
            locator_kind="slide",
        )

    title, raw_content, table_count = slides_data[slide_num - 1]
    content, truncated = _apply_max_chars(raw_content, max_chars)
    payload = _base_payload(
        ok=True,
        fmt="pptx",
        title=title,
        locator_kind="slide",
        item_count=total_slides,
        warnings=[],
    )
    payload.update(
        {
            "locator": f"slide:{slide_num}",
            "content": content,
            "truncated": truncated,
            "meta": {
                "slide_index": slide_num,
                "total_slides": total_slides,
                "table_count": table_count,
            },
        }
    )
    return payload


# --- Cache LRU de documentos quentes (Daemon) ---


class _DocumentCache:
    def __init__(self, max_open: int = DAEMON_MAX_OPEN_DOCS) -> None:
        self._max_open = max(int(max_open), 1)
        self._entries: OrderedDict[str, dict[str, Any]] = OrderedDict()

    def _close_entry(self, entry: dict[str, Any]) -> None:
        if entry.get("kind") == "pdf":
            pdf_doc = entry.get("doc")
            if pdf_doc is not None:
                try:
                    pdf_doc.close()
                except Exception:
                    pass
                entry["doc"] = None
            entry["raw_bytes"] = None

    def _evict_key(self, key: str) -> None:
        entry = self._entries.pop(key, None)
        if entry is not None:
            self._close_entry(entry)

    def _ensure_capacity(self) -> None:
        while len(self._entries) >= self._max_open:
            _, evicted = self._entries.popitem(last=False)
            self._close_entry(evicted)

    def _get_valid_entry(self, file_path: Path, kind: str) -> tuple[str, tuple[int, int], dict[str, Any] | None]:
        key = _norm_cache_key(file_path)
        sig = _stat_signature(file_path)
        existing = self._entries.get(key)
        if existing is not None:
            if existing.get("kind") == kind and existing.get("stat_sig") == sig:
                self._entries.move_to_end(key)
                return key, sig, existing
            self._evict_key(key)
        return key, sig, None

    def get_pdf_doc(self, file_path: Path) -> tuple[Any, bool]:
        """Retorna (pdf_doc, caller_must_close). PDFs <= 64 MB ficam em cache."""
        key, sig, existing = self._get_valid_entry(file_path, "pdf")
        if existing is not None and existing.get("doc") is not None:
            return existing["doc"], False

        pdf_doc, raw_bytes = _open_pdf_doc(file_path)
        if raw_bytes is None:
            # Arquivo grande aberto por caminho: não reter handle no Windows.
            return pdf_doc, True

        self._ensure_capacity()
        self._entries[key] = {
            "kind": "pdf",
            "stat_sig": sig,
            "doc": pdf_doc,
            "raw_bytes": raw_bytes,
        }
        return pdf_doc, False

    def get_docx_sections(self, file_path: Path) -> tuple[list[dict[str, Any]], list[str]]:
        key, sig, existing = self._get_valid_entry(file_path, "docx")
        if existing is not None:
            return existing["sections"], existing["warnings"]

        sections, warnings = _extract_docx_sections(file_path)
        self._ensure_capacity()
        self._entries[key] = {
            "kind": "docx",
            "stat_sig": sig,
            "sections": sections,
            "warnings": warnings,
        }
        return sections, warnings

    def get_xlsx_sheet(self, file_path: Path, sheet_name: str) -> dict[str, Any]:
        key, sig, existing = self._get_valid_entry(file_path, "xlsx")
        if existing is not None:
            sheets: dict[str, dict[str, Any]] = existing["sheets"]
            if sheet_name in sheets:
                return sheets[sheet_name]
            sheet_data = _read_xlsx_sheet_data(file_path, sheet_name)
            sheets[sheet_name] = sheet_data
            return sheet_data

        sheet_data = _read_xlsx_sheet_data(file_path, sheet_name)
        self._ensure_capacity()
        self._entries[key] = {
            "kind": "xlsx",
            "stat_sig": sig,
            "sheets": {sheet_name: sheet_data},
        }
        return sheet_data

    def get_pptx_slides(self, file_path: Path) -> list[tuple[str, str, int]]:
        key, sig, existing = self._get_valid_entry(file_path, "pptx")
        if existing is not None:
            return existing["slides"]

        slides = _extract_pptx_slides(file_path)
        self._ensure_capacity()
        self._entries[key] = {
            "kind": "pptx",
            "stat_sig": sig,
            "slides": slides,
        }
        return slides

    def close_all(self) -> None:
        while self._entries:
            _, entry = self._entries.popitem(last=False)
            self._close_entry(entry)


# --- Índice Full-Text leve (sqlite3 + FTS5 stdlib) ---


def _build_fts_match_query(raw_query: str) -> str:
    tokens = _FTS_TOKEN_RE.findall(raw_query.strip())
    if not tokens:
        return ""
    clauses: list[str] = []
    for tok in tokens:
        escaped = tok.replace('"', '""')
        clauses.append(f'"{escaped}"*')
    return " AND ".join(clauses)


class _FullTextIndex:
    def __init__(self) -> None:
        self._conns: dict[str, sqlite3.Connection] = {}

    def _get_conn(self, db_path: str) -> sqlite3.Connection:
        clean_db = db_path.strip() if db_path else ":memory:"
        key = clean_db if clean_db == ":memory:" else _norm_cache_key(Path(clean_db))
        conn = self._conns.get(key)
        if conn is not None:
            return conn
        if clean_db != ":memory:":
            Path(clean_db).parent.mkdir(parents=True, exist_ok=True)
        conn = sqlite3.connect(clean_db, check_same_thread=False)
        conn.execute(
            "CREATE VIRTUAL TABLE IF NOT EXISTS docs_fts USING fts5("
            "source_id UNINDEXED, locator UNINDEXED, title, body, "
            "tokenize = 'unicode61 remove_diacritics 2')"
        )
        conn.commit()
        self._conns[key] = conn
        return conn

    def index_texts(
        self,
        items: list[dict[str, Any]],
        *,
        replace: bool = False,
        db_path: str = "",
    ) -> dict[str, Any]:
        conn = self._get_conn(db_path)
        if replace:
            conn.execute("DELETE FROM docs_fts")

        indexed = 0
        for raw_item in items:
            if not isinstance(raw_item, dict):
                continue
            source_id = str(raw_item.get("source_id", "")).strip()
            locator = str(raw_item.get("locator", "")).strip()
            title = str(raw_item.get("title", "")).strip()
            body = str(raw_item.get("text", raw_item.get("body", "")))
            if not source_id:
                continue
            if not replace:
                conn.execute(
                    "DELETE FROM docs_fts WHERE source_id = ? AND locator = ?",
                    (source_id, locator),
                )
            conn.execute(
                "INSERT INTO docs_fts (source_id, locator, title, body) VALUES (?, ?, ?, ?)",
                (source_id, locator, title, body),
            )
            indexed += 1

        conn.commit()
        total_row = conn.execute("SELECT COUNT(*) FROM docs_fts").fetchone()
        total_indexed = int(total_row[0]) if total_row else 0
        return {
            "ok": True,
            "error_code": "",
            "error_message": "",
            "indexed": indexed,
            "total_indexed": total_indexed,
        }

    def search_text(
        self,
        query: str,
        *,
        limit: int = 20,
        source_id: str = "",
        db_path: str = "",
    ) -> dict[str, Any]:
        match_expr = _build_fts_match_query(query)
        if not match_expr:
            return {
                "ok": True,
                "error_code": "",
                "error_message": "",
                "query": query,
                "hits": [],
                "count": 0,
            }

        conn = self._get_conn(db_path)
        safe_limit = max(1, min(int(limit), 200))
        clean_source = source_id.strip()
        if clean_source:
            rows = conn.execute(
                "SELECT source_id, locator, title, "
                "snippet(docs_fts, 3, '', '', '...', 24), bm25(docs_fts) "
                "FROM docs_fts WHERE docs_fts MATCH ? AND source_id = ? "
                "ORDER BY bm25(docs_fts) ASC LIMIT ?",
                (match_expr, clean_source, safe_limit),
            ).fetchall()
        else:
            rows = conn.execute(
                "SELECT source_id, locator, title, "
                "snippet(docs_fts, 3, '', '', '...', 24), bm25(docs_fts) "
                "FROM docs_fts WHERE docs_fts MATCH ? "
                "ORDER BY bm25(docs_fts) ASC LIMIT ?",
                (match_expr, safe_limit),
            ).fetchall()

        hits: list[dict[str, Any]] = []
        for row in rows:
            hits.append(
                {
                    "source_id": str(row[0]),
                    "locator": str(row[1]),
                    "title": str(row[2]),
                    "snippet": str(row[3] or ""),
                    "rank": float(row[4]) if row[4] is not None else 0.0,
                }
            )
        return {
            "ok": True,
            "error_code": "",
            "error_message": "",
            "query": query,
            "hits": hits,
            "count": len(hits),
        }

    def close_all(self) -> None:
        for conn in list(self._conns.values()):
            try:
                conn.close()
            except Exception:
                pass
        self._conns.clear()


# --- Despacho unificado (CLI e Daemon) ---


def run_inspect(
    path_str: str,
    cache: _DocumentCache | None = None,
) -> dict[str, Any]:
    file_path = Path(path_str)
    try:
        fmt, _ = _resolve_document_meta(file_path)
        if fmt == "pdf":
            if cache is not None:
                pdf_doc, must_close = cache.get_pdf_doc(file_path)
                try:
                    return _inspect_pdf(file_path, cached_doc=pdf_doc)
                finally:
                    if must_close:
                        try:
                            pdf_doc.close()
                        except Exception:
                            pass
            return _inspect_pdf(file_path)
        if fmt == "docx":
            cached = cache.get_docx_sections(file_path) if cache is not None else None
            return _inspect_docx(file_path, cached_sections=cached)
        if fmt == "xlsx":
            return _inspect_xlsx(file_path)
        if fmt == "pptx":
            cached_slides = cache.get_pptx_slides(file_path) if cache is not None else None
            return _inspect_pptx(file_path, cached_slides=cached_slides)
        raise SidecarError("UNSUPPORTED_FORMAT", f"Formato não suportado: {fmt}")
    except SidecarError as err:
        payload = _base_payload(
            ok=False,
            error_code=err.error_code,
            error_message=err.error_message,
            fmt=err.fmt,
            title=file_path.stem,
            locator_kind=err.locator_kind,
            item_count=0,
            warnings=err.warnings,
        )
        payload["items"] = []
        return payload
    except Exception as exc:
        payload = _base_payload(
            ok=False,
            error_code="PARSE_ERROR",
            error_message=f"Erro inesperado ao inspecionar '{file_path.name}': {exc}",
            fmt=FORMAT_INFO.get(file_path.suffix.lower(), ("", ""))[0],
            title=file_path.stem,
            locator_kind=FORMAT_INFO.get(file_path.suffix.lower(), ("", ""))[1],
            item_count=0,
        )
        payload["items"] = []
        return payload


def run_inspect_batch(
    paths: list[str],
    cache: _DocumentCache | None = None,
) -> dict[str, Any]:
    results: list[dict[str, Any]] = []
    batch_warnings: list[str] = []

    for raw_path in paths:
        path_str = str(raw_path).strip()
        file_path = Path(path_str)
        try:
            fmt, _ = _resolve_document_meta(file_path)
            if fmt == "pdf":
                if cache is not None:
                    pdf_doc, must_close = cache.get_pdf_doc(file_path)
                    try:
                        entry = _inspect_pdf_fast_counts(file_path, cached_doc=pdf_doc)
                    finally:
                        if must_close:
                            try:
                                pdf_doc.close()
                            except Exception:
                                pass
                else:
                    entry = _inspect_pdf_fast_counts(file_path)
            elif fmt == "docx":
                cached = cache.get_docx_sections(file_path) if cache is not None else None
                entry = _inspect_docx(file_path, cached_sections=cached)
                entry["page_count"] = entry["item_count"]
            elif fmt == "xlsx":
                entry = _inspect_xlsx(file_path)
                entry["page_count"] = entry["item_count"]
            elif fmt == "pptx":
                cached_slides = cache.get_pptx_slides(file_path) if cache is not None else None
                entry = _inspect_pptx(file_path, cached_slides=cached_slides)
                entry["page_count"] = entry["item_count"]
            else:
                raise SidecarError("UNSUPPORTED_FORMAT", f"Formato não suportado: {fmt}")
            entry["path"] = path_str
            results.append(entry)
        except SidecarError as err:
            entry = _base_payload(
                ok=False,
                error_code=err.error_code,
                error_message=err.error_message,
                fmt=err.fmt,
                title=file_path.stem,
                locator_kind=err.locator_kind,
                item_count=0,
                warnings=err.warnings,
            )
            entry["path"] = path_str
            entry["page_count"] = 0
            entry["items"] = []
            results.append(entry)
        except Exception as exc:
            fmt_guess, loc_guess = FORMAT_INFO.get(file_path.suffix.lower(), ("", ""))
            entry = _base_payload(
                ok=False,
                error_code="PARSE_ERROR",
                error_message=f"Erro inesperado ao inspecionar '{file_path.name}': {exc}",
                fmt=fmt_guess,
                title=file_path.stem,
                locator_kind=loc_guess,
                item_count=0,
            )
            entry["path"] = path_str
            entry["page_count"] = 0
            entry["items"] = []
            results.append(entry)

    payload = _base_payload(
        ok=True,
        fmt="batch",
        title="inspect_batch",
        locator_kind="",
        item_count=len(results),
        warnings=batch_warnings,
    )
    payload["results"] = results
    return payload


def _load_batch_paths(manifest_path: str, cli_paths: list[str]) -> list[str]:
    paths: list[str] = []
    if manifest_path:
        manifest_file = Path(manifest_path)
        if not manifest_file.exists() or not manifest_file.is_file():
            raise SidecarError(
                "FILE_NOT_FOUND",
                f"Manifesto de lote não encontrado: {manifest_file}",
                fmt="batch",
            )
        try:
            raw_data = json.loads(manifest_file.read_text(encoding="utf-8"))
        except Exception as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao ler manifesto JSON '{manifest_file.name}': {exc}",
                fmt="batch",
            ) from exc

        if isinstance(raw_data, list):
            paths.extend(str(item) for item in raw_data)
        elif isinstance(raw_data, dict) and isinstance(raw_data.get("paths"), list):
            paths.extend(str(item) for item in raw_data["paths"])
        else:
            raise SidecarError(
                "PARSE_ERROR",
                "Manifesto de lote inválido (esperado lista ou objeto com campo 'paths').",
                fmt="batch",
            )

    if cli_paths:
        paths.extend(cli_paths)
    return paths


def run_read(
    path_str: str,
    locator: str,
    max_chars: int = DEFAULT_MAX_CHARS,
    cache: _DocumentCache | None = None,
) -> dict[str, Any]:
    file_path = Path(path_str)
    try:
        fmt, _ = _resolve_document_meta(file_path)
        if fmt == "pdf":
            if cache is not None:
                pdf_doc, must_close = cache.get_pdf_doc(file_path)
                try:
                    return _read_pdf(file_path, locator, max_chars, cached_doc=pdf_doc)
                finally:
                    if must_close:
                        try:
                            pdf_doc.close()
                        except Exception:
                            pass
            return _read_pdf(file_path, locator, max_chars)
        if fmt == "docx":
            cached = cache.get_docx_sections(file_path) if cache is not None else None
            return _read_docx(file_path, locator, max_chars, cached_sections=cached)
        if fmt == "xlsx":
            cached_sheet: dict[str, Any] | None = None
            if cache is not None and locator.startswith("sheet:"):
                sheet_name = locator[len("sheet:") :]
                if sheet_name:
                    cached_sheet = cache.get_xlsx_sheet(file_path, sheet_name)
            return _read_xlsx(file_path, locator, max_chars, cached_sheet=cached_sheet)
        if fmt == "pptx":
            cached_slides = cache.get_pptx_slides(file_path) if cache is not None else None
            return _read_pptx(file_path, locator, max_chars, cached_slides=cached_slides)
        raise SidecarError("UNSUPPORTED_FORMAT", f"Formato não suportado: {fmt}")
    except SidecarError as err:
        payload = _base_payload(
            ok=False,
            error_code=err.error_code,
            error_message=err.error_message,
            fmt=err.fmt,
            title=file_path.stem,
            locator_kind=err.locator_kind,
            item_count=0,
            warnings=err.warnings,
        )
        payload.update(
            {
                "locator": locator,
                "content": "",
                "truncated": False,
                "meta": {},
            }
        )
        return payload
    except Exception as exc:
        fmt_guess, loc_guess = FORMAT_INFO.get(file_path.suffix.lower(), ("", ""))
        payload = _base_payload(
            ok=False,
            error_code="PARSE_ERROR",
            error_message=f"Erro inesperado ao ler '{file_path.name}' ({locator}): {exc}",
            fmt=fmt_guess,
            title=file_path.stem,
            locator_kind=loc_guess,
            item_count=0,
        )
        payload.update(
            {
                "locator": locator,
                "content": "",
                "truncated": False,
                "meta": {},
            }
        )
        return payload


def run_render(
    path_str: str,
    locator: str,
    out_png_str: str,
    max_side: int = DEFAULT_RENDER_MAX_SIDE,
    cache: _DocumentCache | None = None,
) -> dict[str, Any]:
    file_path = Path(path_str)
    out_png = Path(out_png_str)
    try:
        if cache is not None and file_path.suffix.lower() == ".pdf" and file_path.is_file():
            pdf_doc, must_close = cache.get_pdf_doc(file_path)
            try:
                return _render_pdf(file_path, locator, out_png, max_side, cached_doc=pdf_doc)
            finally:
                if must_close:
                    try:
                        pdf_doc.close()
                    except Exception:
                        pass
        return _render_pdf(file_path, locator, out_png, max_side)
    except SidecarError as err:
        payload = _base_payload(
            ok=False,
            error_code=err.error_code,
            error_message=err.error_message,
            fmt=err.fmt or "pdf",
            title=file_path.stem,
            locator_kind=err.locator_kind or "page",
            item_count=0,
            warnings=err.warnings,
        )
        payload.update(
            {
                "locator": locator,
                "png_path": str(out_png),
                "width": 0,
                "height": 0,
            }
        )
        return payload
    except Exception as exc:
        payload = _base_payload(
            ok=False,
            error_code="PARSE_ERROR",
            error_message=f"Erro inesperado ao renderizar '{file_path.name}' ({locator}): {exc}",
            fmt="pdf",
            title=file_path.stem,
            locator_kind="page",
            item_count=0,
        )
        payload.update(
            {
                "locator": locator,
                "png_path": str(out_png),
                "width": 0,
                "height": 0,
            }
        )
        return payload


def run_pdf_page(
    path_str: str,
    page_num: int,
    *,
    prefer_image: bool = False,
    allow_auto_image_fallback: bool = True,
    max_side: int = DEFAULT_RENDER_MAX_SIDE,
    max_chars: int = DEFAULT_MAX_CHARS,
    raw_rgba: bool = True,
    cache: _DocumentCache | None = None,
) -> tuple[dict[str, Any], bytes]:
    file_path = Path(path_str)
    try:
        if cache is not None and file_path.suffix.lower() == ".pdf" and file_path.is_file():
            pdf_doc, must_close = cache.get_pdf_doc(file_path)
            try:
                return _read_or_render_pdf_page_unified(
                    file_path,
                    page_num,
                    prefer_image=prefer_image,
                    allow_auto_image_fallback=allow_auto_image_fallback,
                    max_side=max_side,
                    max_chars=max_chars,
                    raw_rgba=raw_rgba,
                    cached_doc=pdf_doc,
                )
            finally:
                if must_close:
                    try:
                        pdf_doc.close()
                    except Exception:
                        pass
        return _read_or_render_pdf_page_unified(
            file_path,
            page_num,
            prefer_image=prefer_image,
            allow_auto_image_fallback=allow_auto_image_fallback,
            max_side=max_side,
            max_chars=max_chars,
            raw_rgba=raw_rgba,
        )
    except SidecarError as err:
        payload = _base_payload(
            ok=False,
            error_code=err.error_code,
            error_message=err.error_message,
            fmt=err.fmt or "pdf",
            title=file_path.stem,
            locator_kind=err.locator_kind or "page",
            item_count=0,
            warnings=err.warnings,
        )
        payload.update(
            {
                "kind": "error",
                "locator": f"page:{page_num}",
                "binary_bytes": 0,
            }
        )
        return payload, b""
    except Exception as exc:
        payload = _base_payload(
            ok=False,
            error_code="PARSE_ERROR",
            error_message=f"Erro inesperado em pdf_page '{file_path.name}' (page:{page_num}): {exc}",
            fmt="pdf",
            title=file_path.stem,
            locator_kind="page",
            item_count=0,
        )
        payload.update(
            {
                "kind": "error",
                "locator": f"page:{page_num}",
                "binary_bytes": 0,
            }
        )
        return payload, b""


# --- Modo Daemon Loopback TCP ---


def _write_handshake_atomic(handshake_path: Path, port: int, pid: int) -> None:
    handshake_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = handshake_path.with_name(f"{handshake_path.name}.tmp.{pid}")
    payload = json.dumps({"ok": True, "port": int(port), "pid": int(pid)})
    tmp_path.write_text(payload, encoding="utf-8")
    os.replace(str(tmp_path), str(handshake_path))


def _send_json_response(
    conn: socket.socket,
    header: dict[str, Any],
    binary_payload: bytes = b"",
) -> None:
    if binary_payload:
        header = dict(header)
        header["binary_bytes"] = len(binary_payload)
    line = (json.dumps(header, ensure_ascii=False) + "\n").encode("utf-8")
    conn.sendall(line)
    if binary_payload:
        conn.sendall(binary_payload)


def _start_parent_watchdog(
    parent_pid: int,
    idle_timeout: float,
    stop_event: threading.Event,
    activity_state: dict[str, float],
    activity_lock: threading.Lock,
) -> threading.Thread:
    def _watchdog_loop() -> None:
        kernel32: Any = None
        proc_handle: Any = None
        use_win32 = sys.platform == "win32" and parent_pid > 0
        if use_win32:
            try:
                kernel32 = ctypes.windll.kernel32
                kernel32.OpenProcess.restype = ctypes.c_void_p
                kernel32.OpenProcess.argtypes = [
                    ctypes.c_uint32,
                    ctypes.c_int,
                    ctypes.c_uint32,
                ]
                kernel32.WaitForSingleObject.restype = ctypes.c_uint32
                kernel32.WaitForSingleObject.argtypes = [
                    ctypes.c_void_p,
                    ctypes.c_uint32,
                ]
                kernel32.CloseHandle.argtypes = [ctypes.c_void_p]
                proc_handle = kernel32.OpenProcess(WIN_SYNCHRONIZE, 0, int(parent_pid))
                if not proc_handle:
                    last_err = kernel32.GetLastError()
                    if last_err == WIN_ERROR_INVALID_PARAMETER:
                        stop_event.set()
                        return
            except Exception:
                proc_handle = None

        try:
            while not stop_event.is_set():
                if proc_handle and kernel32 is not None:
                    wait_res = kernel32.WaitForSingleObject(proc_handle, 500)
                    if wait_res == WIN_WAIT_OBJECT_0:
                        stop_event.set()
                        return
                else:
                    stop_event.wait(0.25)
                    if parent_pid > 0 and sys.platform != "win32":
                        try:
                            os.kill(parent_pid, 0)
                        except OSError:
                            stop_event.set()
                            return

                if idle_timeout > 0:
                    with activity_lock:
                        elapsed = time.monotonic() - activity_state["last"]
                    if elapsed >= idle_timeout:
                        stop_event.set()
                        return
        finally:
            if proc_handle and kernel32 is not None:
                try:
                    kernel32.CloseHandle(proc_handle)
                except Exception:
                    pass

    thread = threading.Thread(target=_watchdog_loop, name="sidecar-watchdog", daemon=True)
    thread.start()
    return thread


def _dispatch_daemon_request(
    req: dict[str, Any],
    cache: _DocumentCache,
    fts_index: _FullTextIndex,
    stop_event: threading.Event,
) -> tuple[dict[str, Any], bytes, bool]:
    """Retorna (header_dict, binary_bytes, should_shutdown)."""
    cmd = str(req.get("cmd", "")).strip().lower()

    if cmd == "ping":
        return (
            {
                "ok": True,
                "error_code": "",
                "error_message": "",
                "pid": os.getpid(),
                "binary_bytes": 0,
            },
            b"",
            False,
        )

    if cmd == "shutdown":
        stop_event.set()
        return (
            {
                "ok": True,
                "error_code": "",
                "error_message": "",
                "pid": os.getpid(),
                "binary_bytes": 0,
            },
            b"",
            True,
        )

    if cmd == "inspect":
        path_str = str(req.get("path", "")).strip()
        return run_inspect(path_str, cache=cache), b"", False

    if cmd in ("inspect_batch", "inspect-batch"):
        raw_paths = req.get("paths", [])
        if not isinstance(raw_paths, list):
            return (
                _base_payload(
                    ok=False,
                    error_code="PARSE_ERROR",
                    error_message="Campo 'paths' inválido em inspect_batch.",
                    fmt="batch",
                ),
                b"",
                False,
            )
        return run_inspect_batch([str(p) for p in raw_paths], cache=cache), b"", False

    if cmd == "read":
        path_str = str(req.get("path", "")).strip()
        locator = str(req.get("locator", ""))
        max_chars = int(req.get("max_chars", DEFAULT_MAX_CHARS))
        return run_read(path_str, locator, max_chars, cache=cache), b"", False

    if cmd == "render":
        path_str = str(req.get("path", "")).strip()
        locator = str(req.get("locator", ""))
        out_png = str(req.get("out_png", "")).strip()
        max_side = int(req.get("max_side", DEFAULT_RENDER_MAX_SIDE))
        return run_render(path_str, locator, out_png, max_side, cache=cache), b"", False

    if cmd == "pdf_page":
        path_str = str(req.get("path", "")).strip()
        raw_page = req.get("page", None)
        if raw_page is None:
            loc = str(req.get("locator", "page:1"))
            try:
                page_num = _parse_positive_index(loc, "page", "pdf", "page")
            except SidecarError as err:
                return (
                    _base_payload(
                        ok=False,
                        error_code=err.error_code,
                        error_message=err.error_message,
                        fmt="pdf",
                        locator_kind="page",
                    ),
                    b"",
                    False,
                )
        else:
            try:
                page_num = int(raw_page)
            except (TypeError, ValueError):
                return (
                    _base_payload(
                        ok=False,
                        error_code="LOCATOR_NOT_FOUND",
                        error_message=f"Número de página inválido: {raw_page}",
                        fmt="pdf",
                        locator_kind="page",
                    ),
                    b"",
                    False,
                )

        prefer_image = bool(req.get("prefer_image", False))
        allow_auto = bool(req.get("allow_auto_image_fallback", True))
        max_side = int(req.get("max_side", DEFAULT_RENDER_MAX_SIDE))
        max_chars = int(req.get("max_chars", DEFAULT_MAX_CHARS))
        raw_rgba = bool(req.get("raw_rgba", True))
        header, bin_data = run_pdf_page(
            path_str,
            page_num,
            prefer_image=prefer_image,
            allow_auto_image_fallback=allow_auto,
            max_side=max_side,
            max_chars=max_chars,
            raw_rgba=raw_rgba,
            cache=cache,
        )
        return header, bin_data, False

    if cmd == "index_texts":
        items = req.get("items", [])
        if not isinstance(items, list):
            return (
                _base_payload(
                    ok=False,
                    error_code="PARSE_ERROR",
                    error_message="Campo 'items' inválido em index_texts.",
                ),
                b"",
                False,
            )
        replace = bool(req.get("replace", False))
        db_path = str(req.get("db_path", "")).strip()
        return fts_index.index_texts(items, replace=replace, db_path=db_path), b"", False

    if cmd == "search_text":
        query = str(req.get("query", ""))
        limit = int(req.get("limit", 20))
        source_id = str(req.get("source_id", "")).strip()
        db_path = str(req.get("db_path", "")).strip()
        return (
            fts_index.search_text(query, limit=limit, source_id=source_id, db_path=db_path),
            b"",
            False,
        )

    return (
        _base_payload(
            ok=False,
            error_code="UNKNOWN_COMMAND",
            error_message=f"Comando desconhecido no daemon: '{cmd}'.",
        ),
        b"",
        False,
    )


def run_daemon(
    parent_pid: int,
    token: str,
    handshake_file: str,
    idle_timeout: float = DAEMON_DEFAULT_IDLE_TIMEOUT,
) -> int:
    clean_token = token.strip()
    if not clean_token:
        sys.stderr.write("ERROR: --token obrigatório no modo --daemon.\n")
        return 2
    if not handshake_file.strip():
        sys.stderr.write("ERROR: --handshake-file obrigatório no modo --daemon.\n")
        return 2

    cache = _DocumentCache(max_open=DAEMON_MAX_OPEN_DOCS)
    fts_index = _FullTextIndex()
    stop_event = threading.Event()
    exec_lock = threading.Lock()
    activity_lock = threading.Lock()
    activity_state = {"last": time.monotonic()}

    server_sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server_sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server_sock.bind(("127.0.0.1", 0))
    server_sock.listen(8)
    server_sock.settimeout(0.25)
    bound_port = int(server_sock.getsockname()[1])

    try:
        _write_handshake_atomic(Path(handshake_file), bound_port, os.getpid())
        _start_parent_watchdog(
            parent_pid,
            float(idle_timeout),
            stop_event,
            activity_state,
            activity_lock,
        )

        def _handle_client(conn: socket.socket) -> None:
            buf = bytearray()
            try:
                conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                conn.settimeout(1.0)
                while not stop_event.is_set():
                    try:
                        chunk = conn.recv(65536)
                    except socket.timeout:
                        continue
                    except OSError:
                        break
                    if not chunk:
                        break
                    buf.extend(chunk)
                    if len(buf) > DAEMON_MAX_REQUEST_BYTES:
                        _send_json_response(
                            conn,
                            _base_payload(
                                ok=False,
                                error_code="REQUEST_TOO_LARGE",
                                error_message="Requisição excedeu o limite de tamanho.",
                            ),
                        )
                        break

                    while True:
                        nl_idx = buf.find(b"\n")
                        if nl_idx == -1:
                            break
                        raw_line = bytes(buf[:nl_idx])
                        del buf[: nl_idx + 1]
                        if not raw_line.strip():
                            continue

                        try:
                            req = json.loads(raw_line.decode("utf-8"))
                        except Exception as exc:
                            _send_json_response(
                                conn,
                                _base_payload(
                                    ok=False,
                                    error_code="PARSE_ERROR",
                                    error_message=f"JSON de requisição inválido: {exc}",
                                ),
                            )
                            continue

                        if not isinstance(req, dict):
                            _send_json_response(
                                conn,
                                _base_payload(
                                    ok=False,
                                    error_code="PARSE_ERROR",
                                    error_message="Requisição deve ser um objeto JSON.",
                                ),
                            )
                            continue

                        req_token = str(req.get("token", ""))
                        if not hmac.compare_digest(req_token, clean_token):
                            _send_json_response(
                                conn,
                                _base_payload(
                                    ok=False,
                                    error_code="UNAUTHORIZED",
                                    error_message="Token de autenticação inválido.",
                                ),
                            )
                            continue

                        with activity_lock:
                            activity_state["last"] = time.monotonic()

                        with exec_lock:
                            try:
                                header, bin_data, should_shutdown = _dispatch_daemon_request(
                                    req, cache, fts_index, stop_event
                                )
                            except Exception as exc:
                                header = _base_payload(
                                    ok=False,
                                    error_code="PARSE_ERROR",
                                    error_message=f"Erro interno no daemon: {exc}",
                                )
                                bin_data = b""
                                should_shutdown = False

                        _send_json_response(conn, header, bin_data)
                        if should_shutdown:
                            return
            except OSError:
                pass
            finally:
                try:
                    conn.close()
                except Exception:
                    pass

        while not stop_event.is_set():
            try:
                client_conn, _ = server_sock.accept()
            except socket.timeout:
                continue
            except OSError:
                break
            worker = threading.Thread(
                target=_handle_client,
                args=(client_conn,),
                daemon=True,
            )
            worker.start()
    finally:
        stop_event.set()
        try:
            server_sock.close()
        except Exception:
            pass
        with exec_lock:
            cache.close_all()
            fts_index.close_all()

    return 0


# --- Parser CLI ---


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="extract_doc.py",
        description="Sidecar CLI/Daemon da Biblioteca para inspeção e leitura sob demanda de PDF/Office.",
    )
    parser.add_argument(
        "--daemon",
        action="store_true",
        help="Executa em modo daemon loopback TCP persistente.",
    )
    parser.add_argument(
        "--parent-pid",
        type=int,
        default=0,
        help="PID do processo pai monitorado pelo watchdog no modo --daemon.",
    )
    parser.add_argument(
        "--token",
        default="",
        help="Token hexadecimal obrigatório em cada requisição no modo --daemon.",
    )
    parser.add_argument(
        "--handshake-file",
        default="",
        help="Arquivo JSON gravado atomicamente com porta e PID no modo --daemon.",
    )
    parser.add_argument(
        "--idle-timeout",
        type=float,
        default=DAEMON_DEFAULT_IDLE_TIMEOUT,
        help=f"Timeout de ociosidade em segundos no modo --daemon (padrão: {int(DAEMON_DEFAULT_IDLE_TIMEOUT)}).",
    )

    subparsers = parser.add_subparsers(dest="command", required=False)

    inspect_parser = subparsers.add_parser("inspect", help="Indexa páginas/seções/abas/slides.")
    inspect_parser.add_argument("--path", required=True, help="Caminho do documento.")
    inspect_parser.add_argument("--out", default="", help="Arquivo JSON UTF-8 de saída.")

    batch_parser = subparsers.add_parser(
        "inspect-batch",
        help="Inspeciona vários documentos em lote (PDF retorna page_count rápido sem renderizar).",
    )
    batch_parser.add_argument(
        "--manifest",
        default="",
        help="Arquivo JSON UTF-8 contendo lista de caminhos ou {'paths': [...]}.",
    )
    batch_parser.add_argument(
        "--paths",
        nargs="*",
        default=[],
        help="Lista opcional de caminhos diretamente via CLI.",
    )
    batch_parser.add_argument("--out", default="", help="Arquivo JSON UTF-8 de saída.")

    read_parser = subparsers.add_parser("read", help="Lê conteúdo de um locator específico.")
    read_parser.add_argument("--path", required=True, help="Caminho do documento.")
    read_parser.add_argument("--locator", required=True, help="Locator (page:, section:, sheet:, slide:).")
    read_parser.add_argument(
        "--max-chars",
        type=int,
        default=DEFAULT_MAX_CHARS,
        help=f"Limite máximo de caracteres no retorno (padrão: {DEFAULT_MAX_CHARS}).",
    )
    read_parser.add_argument("--out", default="", help="Arquivo JSON UTF-8 de saída.")

    render_parser = subparsers.add_parser(
        "render",
        help="Renderiza uma página de PDF em PNG sob demanda.",
    )
    render_parser.add_argument("--path", required=True, help="Caminho do arquivo PDF.")
    render_parser.add_argument("--locator", required=True, help="Locator de página (ex.: page:1).")
    render_parser.add_argument("--out-png", required=True, help="Caminho de saída do PNG.")
    render_parser.add_argument(
        "--max-side",
        type=int,
        default=DEFAULT_RENDER_MAX_SIDE,
        help=f"Maior lado máximo em pixels (padrão: {DEFAULT_RENDER_MAX_SIDE}).",
    )
    render_parser.add_argument("--out", default="", help="Arquivo JSON UTF-8 de saída.")

    return parser


def _emit_payload(payload: dict[str, Any], out_path: str) -> None:
    serialized = json.dumps(payload, ensure_ascii=False, indent=2)
    if out_path:
        target = Path(out_path)
        target.write_text(serialized, encoding="utf-8")
    else:
        print(serialized)


def main(argv: list[str] | None = None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if hasattr(sys.stderr, "reconfigure"):
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")

    parser = _build_parser()
    args = parser.parse_args(argv)

    if args.daemon:
        return run_daemon(
            parent_pid=args.parent_pid,
            token=args.token,
            handshake_file=args.handshake_file,
            idle_timeout=args.idle_timeout,
        )

    if not args.command:
        parser.error("Informe um subcomando (inspect, inspect-batch, read, render) ou --daemon.")
        return 2

    out_path = getattr(args, "out", "")
    try:
        if args.command == "inspect":
            payload = run_inspect(args.path)
        elif args.command == "inspect-batch":
            batch_paths = _load_batch_paths(args.manifest, list(args.paths))
            payload = run_inspect_batch(batch_paths)
        elif args.command == "read":
            payload = run_read(args.path, args.locator, args.max_chars)
        elif args.command == "render":
            payload = run_render(args.path, args.locator, args.out_png, args.max_side)
        else:
            parser.error(f"Comando desconhecido: {args.command}")
            return 2
    except SidecarError as err:
        payload = _base_payload(
            ok=False,
            error_code=err.error_code,
            error_message=err.error_message,
            fmt=err.fmt or ("batch" if args.command == "inspect-batch" else ""),
            locator_kind=err.locator_kind,
            item_count=0,
            warnings=err.warnings,
        )
        if args.command == "inspect-batch":
            payload["results"] = []
    except Exception as exc:
        payload = _base_payload(
            ok=False,
            error_code="PARSE_ERROR",
            error_message=f"Erro global não tratado no sidecar: {exc}",
            fmt="batch" if args.command == "inspect-batch" else "",
            item_count=0,
        )
        if args.command == "inspect-batch":
            payload["results"] = []

    _emit_payload(payload, out_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
