from __future__ import annotations

import argparse
import json
import sys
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


# --- PDF (pypdf + pypdfium2) ---


def _import_pypdf() -> Any:
    try:
        import pypdf
    except ImportError as exc:
        raise SidecarError(
            "MISSING_DEPENDENCY",
            "Dependência Python ausente: pypdf. Instale via sidecar/requirements.txt.",
            fmt="pdf",
            locator_kind="page",
        ) from exc
    return pypdf


def _open_pdf_reader(file_path: Path) -> Any:
    pypdf = _import_pypdf()
    try:
        reader = pypdf.PdfReader(str(file_path))
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao abrir PDF '{file_path.name}': {exc}",
            fmt="pdf",
            locator_kind="page",
        ) from exc

    if reader.is_encrypted:
        raise SidecarError(
            "ENCRYPTED_PDF",
            f"PDF protegido por senha/criptografia não suportado: {file_path.name}",
            fmt="pdf",
            locator_kind="page",
        )
    return reader


def _inspect_pdf(file_path: Path) -> dict[str, Any]:
    reader = _open_pdf_reader(file_path)
    warnings: list[str] = []
    total_pages = len(reader.pages)
    capped_pages = min(total_pages, MAX_PDF_PAGES)
    if total_pages > MAX_PDF_PAGES:
        warnings.append(
            f"PDF possui {total_pages} páginas; indexação limitada às primeiras {MAX_PDF_PAGES}."
        )

    items: list[dict[str, Any]] = []
    for idx in range(capped_pages):
        page_num = idx + 1
        try:
            text = (reader.pages[idx].extract_text() or "").strip()
        except Exception as exc:  # noqa: BLE001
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


def _inspect_pdf_fast_counts(file_path: Path) -> dict[str, Any]:
    """Conta páginas de PDF em lote sem extrair texto nem renderizar imagens."""
    reader = _open_pdf_reader(file_path)
    warnings: list[str] = []
    total_pages = len(reader.pages)
    capped_pages = min(total_pages, MAX_PDF_PAGES)
    if total_pages > MAX_PDF_PAGES:
        warnings.append(
            f"PDF possui {total_pages} páginas; indexação limitada às primeiras {MAX_PDF_PAGES}."
        )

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


def _read_pdf(file_path: Path, locator: str, max_chars: int) -> dict[str, Any]:
    page_num = _parse_positive_index(locator, "page", "pdf", "page")
    reader = _open_pdf_reader(file_path)
    total_pages = len(reader.pages)
    if page_num > total_pages:
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Página {page_num} inexistente (documento possui {total_pages} páginas).",
            fmt="pdf",
            locator_kind="page",
        )

    warnings: list[str] = []
    try:
        raw_text = (reader.pages[page_num - 1].extract_text() or "").strip()
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao extrair texto da página {page_num}: {exc}",
            fmt="pdf",
            locator_kind="page",
        ) from exc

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


def _import_pdf_render_deps() -> tuple[Any, Any]:
    try:
        import pypdfium2 as pdfium
    except ImportError as exc:
        raise SidecarError(
            "MISSING_DEPENDENCY",
            "Dependência Python ausente: pypdfium2. Instale via sidecar/requirements.txt.",
            fmt="pdf",
            locator_kind="page",
        ) from exc

    try:
        from PIL import Image
    except ImportError as exc:
        raise SidecarError(
            "MISSING_DEPENDENCY",
            "Dependência Python ausente: Pillow. Instale via sidecar/requirements.txt.",
            fmt="pdf",
            locator_kind="page",
        ) from exc

    return pdfium, Image


def _render_pdf(
    file_path: Path,
    locator: str,
    out_png: Path,
    max_side: int = DEFAULT_RENDER_MAX_SIDE,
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

    pdfium, _ = _import_pdf_render_deps()
    pdf_doc: Any = None
    page: Any = None
    bitmap: Any = None
    pil_img: Any = None

    try:
        try:
            pdf_doc = pdfium.PdfDocument(str(file_path))
        except pdfium.PdfiumError as exc:
            if "password" in str(exc).lower():
                raise SidecarError(
                    "ENCRYPTED_PDF",
                    f"PDF protegido por senha/criptografia não suportado: {file_path.name}",
                    fmt="pdf",
                    locator_kind="page",
                ) from exc
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao abrir PDF '{file_path.name}' para renderização: {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc
        except (OSError, ValueError) as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao abrir PDF '{file_path.name}' para renderização: {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc

        total_pages = len(pdf_doc)
        if page_num > total_pages:
            raise SidecarError(
                "LOCATOR_NOT_FOUND",
                f"Página {page_num} inexistente (documento possui {total_pages} páginas).",
                fmt="pdf",
                locator_kind="page",
            )

        try:
            page = pdf_doc[page_num - 1]
            width_pt, height_pt = page.get_size()
            max_dim_pt = max(float(width_pt), float(height_pt), 1.0)
            safe_max_side = max(int(max_side), MIN_RENDER_MAX_SIDE)
            scale = min(float(safe_max_side) / max_dim_pt, MAX_RENDER_SCALE)

            bitmap = page.render(scale=scale, rotation=0)
            pil_img = bitmap.to_pil()
            if pil_img.width > safe_max_side or pil_img.height > safe_max_side:
                pil_img.thumbnail((safe_max_side, safe_max_side))

            pil_img.save(str(out_png), format="PNG")
            out_width, out_height = pil_img.size
        except (pdfium.PdfiumError, OSError, ValueError) as exc:
            raise SidecarError(
                "PARSE_ERROR",
                f"Falha ao renderizar página {page_num} de '{file_path.name}': {exc}",
                fmt="pdf",
                locator_kind="page",
            ) from exc
    finally:
        if pil_img is not None:
            pil_img.close()
        if bitmap is not None:
            bitmap.close()
        if page is not None:
            page.close()
        if pdf_doc is not None:
            pdf_doc.close()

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
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao abrir DOCX '{file_path.name}': {exc}",
            fmt="docx",
            locator_kind="section",
        ) from exc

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


def _inspect_docx(file_path: Path) -> dict[str, Any]:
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


def _read_docx(file_path: Path, locator: str, max_chars: int) -> dict[str, Any]:
    sec_num = _parse_positive_index(locator, "section", "docx", "section")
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
            ws = wb[name]
            preview_lines: list[str] = []
            for row in ws.iter_rows(values_only=True):
                formatted = _format_excel_row(row)
                if formatted:
                    preview_lines.append(formatted)
                if len(preview_lines) >= 4:
                    break

            items.append(
                {
                    "locator": f"sheet:{name}",
                    "title": name,
                    "tags": ["xlsx"],
                    "preview": _make_preview(" / ".join(preview_lines)),
                    "meta": {
                        "sheet_name": name,
                        "max_row": ws.max_row or 0,
                        "max_column": ws.max_column or 0,
                    },
                }
            )
    finally:
        wb.close()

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


def _read_xlsx(file_path: Path, locator: str, max_chars: int) -> dict[str, Any]:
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
    finally:
        wb.close()

    raw_content = "\n".join(lines)
    content, char_truncated = _apply_max_chars(raw_content, max_chars)
    payload = _base_payload(
        ok=True,
        fmt="xlsx",
        title=sheet_name,
        locator_kind="sheet",
        item_count=total_sheets,
        warnings=warnings,
    )
    payload.update(
        {
            "locator": f"sheet:{sheet_name}",
            "content": content,
            "truncated": row_truncated or char_truncated,
            "meta": {
                "sheet_name": sheet_name,
                "rows_read": rows_read,
            },
        }
    )
    return payload


# --- PPTX (python-pptx) ---


def _import_pptx() -> Any:
    try:
        import pptx
    except ImportError as exc:
        raise SidecarError(
            "MISSING_DEPENDENCY",
            "Dependência Python ausente: python-pptx. Instale via sidecar/requirements.txt.",
            fmt="pptx",
            locator_kind="slide",
        ) from exc
    return pptx


def _extract_slide_data(slide: Any, slide_num: int) -> tuple[str, str, int]:
    slide_title = ""
    if slide.shapes.title is not None and slide.shapes.title.has_text_frame:
        slide_title = " ".join(slide.shapes.title.text.split())
    if not slide_title:
        slide_title = f"Slide {slide_num}"

    parts: list[str] = []
    table_count = 0
    for shape in slide.shapes:
        if shape.has_text_frame:
            paragraphs = [p.text.strip() for p in shape.text_frame.paragraphs if p.text.strip()]
            if paragraphs:
                parts.append("\n".join(paragraphs))
        if shape.has_table:
            table_count += 1
            table_lines: list[str] = []
            for row in shape.table.rows:
                cells = [" ".join(cell.text.split()) for cell in row.cells]
                if any(cells):
                    table_lines.append(" | ".join(cells))
            if table_lines:
                parts.append("\n".join(table_lines))

    return slide_title, "\n\n".join(parts), table_count


def _open_pptx(file_path: Path) -> Any:
    pptx = _import_pptx()
    try:
        return pptx.Presentation(str(file_path))
    except Exception as exc:
        raise SidecarError(
            "PARSE_ERROR",
            f"Falha ao abrir apresentação '{file_path.name}': {exc}",
            fmt="pptx",
            locator_kind="slide",
        ) from exc


def _inspect_pptx(file_path: Path) -> dict[str, Any]:
    prs = _open_pptx(file_path)
    warnings: list[str] = []
    slides = list(prs.slides)
    total_slides = len(slides)
    capped_slides = slides[:MAX_SLIDES]
    if total_slides > MAX_SLIDES:
        warnings.append(
            f"Apresentação possui {total_slides} slides; indexação limitada aos primeiros {MAX_SLIDES}."
        )

    items: list[dict[str, Any]] = []
    for idx, slide in enumerate(capped_slides, start=1):
        title, content, table_count = _extract_slide_data(slide, idx)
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


def _read_pptx(file_path: Path, locator: str, max_chars: int) -> dict[str, Any]:
    slide_num = _parse_positive_index(locator, "slide", "pptx", "slide")
    prs = _open_pptx(file_path)
    slides = list(prs.slides)
    total_slides = len(slides)
    if slide_num > total_slides:
        raise SidecarError(
            "LOCATOR_NOT_FOUND",
            f"Slide {slide_num} inexistente (apresentação possui {total_slides} slides).",
            fmt="pptx",
            locator_kind="slide",
        )

    title, raw_content, table_count = _extract_slide_data(slides[slide_num - 1], slide_num)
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


# --- Despacho e CLI ---


def run_inspect(path_str: str) -> dict[str, Any]:
    file_path = Path(path_str)
    try:
        fmt, _ = _resolve_document_meta(file_path)
        if fmt == "pdf":
            return _inspect_pdf(file_path)
        if fmt == "docx":
            return _inspect_docx(file_path)
        if fmt == "xlsx":
            return _inspect_xlsx(file_path)
        if fmt == "pptx":
            return _inspect_pptx(file_path)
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


def run_inspect_batch(paths: list[str]) -> dict[str, Any]:
    results: list[dict[str, Any]] = []
    batch_warnings: list[str] = []

    for raw_path in paths:
        path_str = str(raw_path).strip()
        file_path = Path(path_str)
        try:
            fmt, _ = _resolve_document_meta(file_path)
            if fmt == "pdf":
                entry = _inspect_pdf_fast_counts(file_path)
            elif fmt == "docx":
                entry = _inspect_docx(file_path)
                entry["page_count"] = entry["item_count"]
            elif fmt == "xlsx":
                entry = _inspect_xlsx(file_path)
                entry["page_count"] = entry["item_count"]
            elif fmt == "pptx":
                entry = _inspect_pptx(file_path)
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


def run_read(path_str: str, locator: str, max_chars: int = 12000) -> dict[str, Any]:
    file_path = Path(path_str)
    try:
        fmt, _ = _resolve_document_meta(file_path)
        if fmt == "pdf":
            return _read_pdf(file_path, locator, max_chars)
        if fmt == "docx":
            return _read_docx(file_path, locator, max_chars)
        if fmt == "xlsx":
            return _read_xlsx(file_path, locator, max_chars)
        if fmt == "pptx":
            return _read_pptx(file_path, locator, max_chars)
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


def run_render(
    path_str: str,
    locator: str,
    out_png_str: str,
    max_side: int = DEFAULT_RENDER_MAX_SIDE,
) -> dict[str, Any]:
    file_path = Path(path_str)
    out_png = Path(out_png_str)
    try:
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


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="extract_doc.py",
        description="Sidecar CLI da Biblioteca para inspeção e leitura sob demanda de PDF/Office.",
    )
    subparsers = parser.add_subparsers(dest="command", required=True)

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
        default=12000,
        help="Limite máximo de caracteres no retorno (padrão: 12000).",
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
        sys.stdout.reconfigure(encoding="utf-8")

    parser = _build_parser()
    args = parser.parse_args(argv)

    if args.command == "inspect":
        payload = run_inspect(args.path)
    elif args.command == "inspect-batch":
        try:
            batch_paths = _load_batch_paths(args.manifest, list(args.paths))
            payload = run_inspect_batch(batch_paths)
        except SidecarError as err:
            payload = _base_payload(
                ok=False,
                error_code=err.error_code,
                error_message=err.error_message,
                fmt="batch",
                item_count=0,
                warnings=err.warnings,
            )
            payload["results"] = []
    elif args.command == "read":
        payload = run_read(args.path, args.locator, args.max_chars)
    elif args.command == "render":
        payload = run_render(args.path, args.locator, args.out_png, args.max_side)
    else:
        parser.error(f"Comando desconhecido: {args.command}")
        return 2

    _emit_payload(payload, args.out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())