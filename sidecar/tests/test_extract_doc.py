from __future__ import annotations

import importlib.util
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any

import docx
import openpyxl
import pptx
from pypdf import PdfWriter
from pypdf.generic import DecodedStreamObject, DictionaryObject, NameObject

SCRIPT_PATH = Path(__file__).resolve().parents[1] / "extract_doc.py"


def _load_sidecar_module() -> Any:
    spec = importlib.util.spec_from_file_location("extract_doc", SCRIPT_PATH)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


EXTRACT_DOC = _load_sidecar_module()


def _create_synthetic_pdf(target: Path, pages_text: list[str], password: str = "") -> Path:
    writer = PdfWriter()
    for text in pages_text:
        page = writer.add_blank_page(width=595, height=842)
        if text:
            font = DictionaryObject(
                {
                    NameObject("/Type"): NameObject("/Font"),
                    NameObject("/Subtype"): NameObject("/Type1"),
                    NameObject("/BaseFont"): NameObject("/Helvetica"),
                    NameObject("/Encoding"): NameObject("/WinAnsiEncoding"),
                }
            )
            font_ref = writer._add_object(font)
            page[NameObject("/Resources")] = DictionaryObject(
                {NameObject("/Font"): DictionaryObject({NameObject("/F1"): font_ref})}
            )
            escaped = text.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")
            stream = DecodedStreamObject()
            stream.set_data(b"BT /F1 12 Tf 72 720 Td (" + escaped.encode("cp1252") + b") Tj ET")
            page[NameObject("/Contents")] = writer._add_object(stream)
    if password:
        writer.encrypt(password, algorithm="RC4-128")
    with target.open("wb") as handle:
        writer.write(handle)
    return target


def _create_synthetic_docx(target: Path) -> Path:
    document = docx.Document()
    document.add_heading("Articulação Mecânica", level=1)
    document.add_paragraph("Estudo em grafite com atenção à névoa e escala.")
    table = document.add_table(rows=2, cols=2)
    table.cell(0, 0).text = "Peça"
    table.cell(0, 1).text = "Peso"
    table.cell(1, 0).text = "Ombro"
    table.cell(1, 1).text = "Pesado"
    document.add_heading("Conclusão", level=1)
    document.add_paragraph("Revisão final concluída com acentuação: ação, coração, título.")
    document.save(str(target))
    return target


def _create_synthetic_xlsx(target: Path) -> Path:
    wb = openpyxl.Workbook()
    ws1 = wb.active
    assert ws1 is not None
    ws1.title = "Sonhos"
    ws1.append(["ID", "Título", "Lucidez"])
    ws1.append(["dream_01", "Hangar submerso", 3])
    ws1.append(["dream_02", "Escadaria na névoa", 4])

    ws2 = wb.create_sheet("Resumo")
    ws2.append(["Tema", "Total"])
    ws2.append(["Mecha", 2])
    wb.save(str(target))
    wb.close()
    return target


def _create_synthetic_pptx(target: Path) -> Path:
    prs = pptx.Presentation()
    slide1 = prs.slides.add_slide(prs.slide_layouts[1])
    slide1.shapes.title.text = "Projeto Biblioteca"
    slide1.placeholders[1].text = "Arquivo pessoal no vazio eterno com névoa suave."

    slide2 = prs.slides.add_slide(prs.slide_layouts[5])
    slide2.shapes.title.text = "Tabela de Referências"
    tbl_shape = slide2.shapes.add_table(2, 2, pptx.util.Inches(1), pptx.util.Inches(2), pptx.util.Inches(5), pptx.util.Inches(1.5))
    tbl = tbl_shape.table
    tbl.cell(0, 0).text = "Origem"
    tbl.cell(0, 1).text = "Tag"
    tbl.cell(1, 0).text = "Caderno 2017"
    tbl.cell(1, 1).text = "mecha"
    prs.save(str(target))
    return target


def test_pdf_inspect_read_and_blank_page_warning(tmp_path: Path) -> None:
    pdf_path = _create_synthetic_pdf(
        tmp_path / "caderno_teste.pdf",
        ["Estudo mecânico na biblioteca", ""],
    )

    inspected = EXTRACT_DOC.run_inspect(str(pdf_path))
    assert inspected["ok"] is True
    assert inspected["format"] == "pdf"
    assert inspected["locator_kind"] == "page"
    assert inspected["item_count"] == 2
    assert inspected["items"][0]["locator"] == "page:1"
    assert "mecânico" in inspected["items"][0]["preview"]
    assert any("EMPTY_SCANNED_PAGE" in w for w in inspected["warnings"])

    page1 = EXTRACT_DOC.run_read(str(pdf_path), "page:1", 12000)
    assert page1["ok"] is True
    assert page1["locator"] == "page:1"
    assert "Estudo mecânico na biblioteca" in page1["content"]
    assert page1["truncated"] is False
    assert page1["meta"]["empty_scanned_page"] is False

    page2 = EXTRACT_DOC.run_read(str(pdf_path), "page:2", 12000)
    assert page2["ok"] is True
    assert page2["content"] == ""
    assert page2["meta"]["empty_scanned_page"] is True
    assert any("EMPTY_SCANNED_PAGE" in w for w in page2["warnings"])


def test_encrypted_pdf_returns_explicit_error(tmp_path: Path) -> None:
    pdf_path = _create_synthetic_pdf(
        tmp_path / "protegido.pdf",
        ["Texto secreto"],
        password="senha",
    )

    inspected = EXTRACT_DOC.run_inspect(str(pdf_path))
    assert inspected["ok"] is False
    assert inspected["error_code"] == "ENCRYPTED_PDF"


def test_docx_inspect_and_read_with_table(tmp_path: Path) -> None:
    docx_path = _create_synthetic_docx(tmp_path / "notas.docx")

    inspected = EXTRACT_DOC.run_inspect(str(docx_path))
    assert inspected["ok"] is True
    assert inspected["format"] == "docx"
    assert inspected["locator_kind"] == "section"
    assert inspected["item_count"] == 2
    assert inspected["items"][0]["locator"] == "section:1"
    assert inspected["items"][0]["title"] == "Articulação Mecânica"

    sec1 = EXTRACT_DOC.run_read(str(docx_path), "section:1", 12000)
    assert sec1["ok"] is True
    assert "Ombro | Pesado" in sec1["content"]
    assert sec1["truncated"] is False

    sec2 = EXTRACT_DOC.run_read(str(docx_path), "section:2", 12000)
    assert sec2["ok"] is True
    assert "ação, coração, título" in sec2["content"]


def test_xlsx_inspect_and_read(tmp_path: Path) -> None:
    xlsx_path = _create_synthetic_xlsx(tmp_path / "planilha.xlsx")

    inspected = EXTRACT_DOC.run_inspect(str(xlsx_path))
    assert inspected["ok"] is True
    assert inspected["format"] == "xlsx"
    assert inspected["locator_kind"] == "sheet"
    assert inspected["item_count"] == 2
    assert [it["locator"] for it in inspected["items"]] == ["sheet:Sonhos", "sheet:Resumo"]

    sheet = EXTRACT_DOC.run_read(str(xlsx_path), "sheet:Sonhos", 12000)
    assert sheet["ok"] is True
    assert "dream_01 | Hangar submerso | 3" in sheet["content"]
    assert "Escadaria na névoa" in sheet["content"]


def test_pptx_inspect_and_read_with_table(tmp_path: Path) -> None:
    pptx_path = _create_synthetic_pptx(tmp_path / "apresentacao.pptx")

    inspected = EXTRACT_DOC.run_inspect(str(pptx_path))
    assert inspected["ok"] is True
    assert inspected["format"] == "pptx"
    assert inspected["locator_kind"] == "slide"
    assert inspected["item_count"] == 2
    assert inspected["items"][0]["title"] == "Projeto Biblioteca"

    slide2 = EXTRACT_DOC.run_read(str(pptx_path), "slide:2", 12000)
    assert slide2["ok"] is True
    assert "Caderno 2017 | mecha" in slide2["content"]


def test_cli_out_utf8_accents_and_max_chars_truncation(tmp_path: Path) -> None:
    docx_path = _create_synthetic_docx(tmp_path / "acentos_ptbr.docx")
    out_json = tmp_path / "saida_utf8.json"

    proc = subprocess.run(
        [
            sys.executable,
            str(SCRIPT_PATH),
            "read",
            "--path",
            str(docx_path),
            "--locator",
            "section:2",
            "--max-chars",
            "25",
            "--out",
            str(out_json),
        ],
        check=False,
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    assert proc.returncode == 0
    assert out_json.exists()

    data = json.loads(out_json.read_text(encoding="utf-8"))
    assert data["ok"] is True
    assert data["title"] == "Conclusão"
    assert data["truncated"] is True
    assert len(data["content"]) == 25


def test_error_codes_missing_unsupported_corrupt_and_bad_locator(tmp_path: Path) -> None:
    missing = EXTRACT_DOC.run_inspect(str(tmp_path / "nao_existe.pdf"))
    assert missing["ok"] is False
    assert missing["error_code"] == "FILE_NOT_FOUND"

    legacy_doc = tmp_path / "antigo.doc"
    legacy_doc.write_text("binario antigo", encoding="utf-8")
    unsupported = EXTRACT_DOC.run_inspect(str(legacy_doc))
    assert unsupported["ok"] is False
    assert unsupported["error_code"] == "UNSUPPORTED_FORMAT"

    corrupt_pdf = tmp_path / "corrompido.pdf"
    corrupt_pdf.write_bytes(b"nao e um pdf valido")
    corrupt_res = EXTRACT_DOC.run_inspect(str(corrupt_pdf))
    assert corrupt_res["ok"] is False
    assert corrupt_res["error_code"] == "PARSE_ERROR"

    valid_xlsx = _create_synthetic_xlsx(tmp_path / "abas.xlsx")
    bad_loc = EXTRACT_DOC.run_read(str(valid_xlsx), "sheet:Inexistente", 12000)
    assert bad_loc["ok"] is False
    assert bad_loc["error_code"] == "LOCATOR_NOT_FOUND"


def test_render_pdf_blank_page_generates_png_within_max_side(tmp_path: Path) -> None:
    pdf_path = _create_synthetic_pdf(tmp_path / "manuscrito_vazio.pdf", [""])
    out_png = tmp_path / "page_1.png"
    out_json = tmp_path / "render_out.json"

    proc = subprocess.run(
        [
            sys.executable,
            str(SCRIPT_PATH),
            "render",
            "--path",
            str(pdf_path),
            "--locator",
            "page:1",
            "--out-png",
            str(out_png),
            "--max-side",
            "800",
            "--out",
            str(out_json),
        ],
        check=False,
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    assert proc.returncode == 0
    assert out_json.exists()
    assert out_png.exists()

    data = json.loads(out_json.read_text(encoding="utf-8"))
    assert data["ok"] is True
    assert data["format"] == "pdf"
    assert data["locator"] == "page:1"
    assert data["width"] > 0
    assert data["height"] > 0
    assert max(data["width"], data["height"]) <= 800
    assert out_png.stat().st_size > 0


def test_render_pdf_error_codes(tmp_path: Path) -> None:
    pdf_path = _create_synthetic_pdf(tmp_path / "uma_pagina.pdf", ["Página única"])
    bad_page = EXTRACT_DOC.run_render(
        str(pdf_path),
        "page:5",
        str(tmp_path / "inexistente.png"),
        800,
    )
    assert bad_page["ok"] is False
    assert bad_page["error_code"] == "LOCATOR_NOT_FOUND"

    docx_path = _create_synthetic_docx(tmp_path / "nao_pdf.docx")
    wrong_fmt = EXTRACT_DOC.run_render(
        str(docx_path),
        "page:1",
        str(tmp_path / "wrong.png"),
        800,
    )
    assert wrong_fmt["ok"] is False
    assert wrong_fmt["error_code"] == "UNSUPPORTED_FORMAT"

    missing = EXTRACT_DOC.run_render(
        str(tmp_path / "ausente.pdf"),
        "page:1",
        str(tmp_path / "missing.png"),
        800,
    )
    assert missing["ok"] is False
    assert missing["error_code"] == "FILE_NOT_FOUND"

    enc_pdf = _create_synthetic_pdf(
        tmp_path / "protegido_render.pdf",
        ["Segredo"],
        password="senha",
    )
    encrypted = EXTRACT_DOC.run_render(
        str(enc_pdf),
        "page:1",
        str(tmp_path / "enc.png"),
        800,
    )
    assert encrypted["ok"] is False
    assert encrypted["error_code"] == "ENCRYPTED_PDF"


def test_inspect_batch_manifest_returns_pdf_counts_and_isolates_errors(tmp_path: Path) -> None:
    pdf_dup_ext = _create_synthetic_pdf(
        tmp_path / "Boletim de Ocorrência.pdf.pdf",
        ["Página 1", "", "Página 3"],
    )
    docx_path = _create_synthetic_docx(tmp_path / "Relatório Técnico.docx")
    encrypted_pdf = _create_synthetic_pdf(
        tmp_path / "sigiloso.pdf",
        ["Confidencial"],
        password="senha",
    )
    legacy_doc = tmp_path / "antigo.doc"
    legacy_doc.write_text("conteudo legado", encoding="utf-8")
    missing_pdf = tmp_path / "inexistente.pdf"

    manifest = tmp_path / "batch_manifest.json"
    manifest.write_text(
        json.dumps(
            {
                "paths": [
                    str(pdf_dup_ext),
                    str(docx_path),
                    str(encrypted_pdf),
                    str(legacy_doc),
                    str(missing_pdf),
                ]
            },
            ensure_ascii=False,
        ),
        encoding="utf-8",
    )
    out_json = tmp_path / "batch_out.json"

    proc = subprocess.run(
        [
            sys.executable,
            str(SCRIPT_PATH),
            "inspect-batch",
            "--manifest",
            str(manifest),
            "--out",
            str(out_json),
        ],
        check=False,
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    assert proc.returncode == 0
    assert out_json.exists()

    data = json.loads(out_json.read_text(encoding="utf-8"))
    assert data["ok"] is True
    assert data["format"] == "batch"
    assert data["item_count"] == 5

    results = data["results"]
    assert results[0]["ok"] is True
    assert results[0]["format"] == "pdf"
    assert results[0]["page_count"] == 3
    assert results[0]["items"] == []

    assert results[1]["ok"] is True
    assert results[1]["format"] == "docx"
    assert results[1]["item_count"] == 2

    assert results[2]["ok"] is False
    assert results[2]["error_code"] == "ENCRYPTED_PDF"

    assert results[3]["ok"] is False
    assert results[3]["error_code"] == "UNSUPPORTED_FORMAT"

    assert results[4]["ok"] is False
    assert results[4]["error_code"] == "FILE_NOT_FOUND"


def test_inspect_batch_survives_corrupt_pdf_without_pages(tmp_path: Path) -> None:
    valid_pdf = _create_synthetic_pdf(tmp_path / "valido.pdf", ["Página íntegra"])
    corrupt_no_pages = tmp_path / "sem_pages.pdf"
    corrupt_no_pages.write_bytes(
        b"%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n"
        b"trailer\n<< /Root 1 0 R >>\n%%EOF\n"
    )

    batch = EXTRACT_DOC.run_inspect_batch([str(valid_pdf), str(corrupt_no_pages)])
    assert batch["ok"] is True
    assert batch["item_count"] == 2
    assert batch["results"][0]["ok"] is True
    assert batch["results"][0]["page_count"] == 1
    assert batch["results"][1]["ok"] is False
    assert batch["results"][1]["error_code"] == "PARSE_ERROR"


def test_pptx_extracts_text_inside_grouped_shapes(tmp_path: Path) -> None:
    prs = pptx.Presentation()
    slide = prs.slides.add_slide(prs.slide_layouts[5])
    slide.shapes.title.text = "Slide com Grupo"
    grp = slide.shapes.add_group_shape()
    tb = grp.shapes.add_textbox(
        pptx.util.Inches(1),
        pptx.util.Inches(1),
        pptx.util.Inches(4),
        pptx.util.Inches(1),
    )
    tb.text_frame.text = "Texto dentro de forma agrupada"
    nested = grp.shapes.add_group_shape()
    tb_nested = nested.shapes.add_textbox(
        pptx.util.Inches(1),
        pptx.util.Inches(2),
        pptx.util.Inches(4),
        pptx.util.Inches(1),
    )
    tb_nested.text_frame.text = "Texto em grupo aninhado"
    target = tmp_path / "grupos.pptx"
    prs.save(str(target))

    inspected = EXTRACT_DOC.run_inspect(str(target))
    assert inspected["ok"] is True
    assert "agrupada" in inspected["items"][0]["preview"]

    read_res = EXTRACT_DOC.run_read(str(target), "slide:1", 12000)
    assert read_res["ok"] is True
    assert "Texto dentro de forma agrupada" in read_res["content"]
    assert "Texto em grupo aninhado" in read_res["content"]


def test_daemon_tcp_ping_read_pdf_page_rgba_fts5_and_shutdown(tmp_path: Path) -> None:
    import socket

    pdf_path = _create_synthetic_pdf(
        tmp_path / "daemon_doc.pdf",
        ["Articulação mecânica na névoa", ""],
    )
    handshake = tmp_path / "daemon_hs.json"
    token = "a1b2c3d4e5f60718293a4b5c6d7e8f90"

    proc = subprocess.Popen(
        [
            sys.executable,
            str(SCRIPT_PATH),
            "--daemon",
            "--parent-pid",
            str(os.getpid()),
            "--token",
            token,
            "--handshake-file",
            str(handshake),
            "--idle-timeout",
            "30",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )

    try:
        import time

        deadline = time.monotonic() + 5.0
        while not handshake.exists() and time.monotonic() < deadline:
            assert proc.poll() is None, "Daemon encerrou prematuramente"
            time.sleep(0.02)
        assert handshake.exists(), "Handshake do daemon não foi criado"
        hs = json.loads(handshake.read_text(encoding="utf-8"))
        assert hs["ok"] is True
        port = int(hs["port"])
        assert port > 0

        def _send_recv(sock: socket.socket, req: dict[str, Any]) -> tuple[dict[str, Any], bytes]:
            sock.sendall((json.dumps(req) + "\n").encode("utf-8"))
            buf = bytearray()
            while b"\n" not in buf:
                chunk = sock.recv(65536)
                assert chunk, "Conexão fechada inesperadamente"
                buf.extend(chunk)
            nl = buf.index(b"\n")
            header = json.loads(buf[:nl].decode("utf-8"))
            rest = bytes(buf[nl + 1 :])
            expected_bin = int(header.get("binary_bytes", 0))
            while len(rest) < expected_bin:
                chunk = sock.recv(65536)
                assert chunk, "Payload binário truncado"
                rest += chunk
            return header, rest[:expected_bin]

        with socket.create_connection(("127.0.0.1", port), timeout=5.0) as sock:
            # 1. Token inválido deve retornar UNAUTHORIZED
            unauth, _ = _send_recv(sock, {"token": "wrong", "cmd": "ping"})
            assert unauth["ok"] is False
            assert unauth["error_code"] == "UNAUTHORIZED"

            # 2. Ping válido (no Windows venv, python.exe pode ser launcher que delega ao PID filho em hs["pid"])
            ping, _ = _send_recv(sock, {"token": token, "cmd": "ping"})
            assert ping["ok"] is True
            assert int(ping["pid"]) == int(hs["pid"])
            assert int(ping["pid"]) > 0

            # 3. Read texto
            read_res, _ = _send_recv(
                sock,
                {"token": token, "cmd": "read", "path": str(pdf_path), "locator": "page:1"},
            )
            assert read_res["ok"] is True
            assert "Articulação mecânica" in read_res["content"]

            # 4. pdf_page raw_rgba em 384 px
            img_hdr, img_bytes = _send_recv(
                sock,
                {
                    "token": token,
                    "cmd": "pdf_page",
                    "path": str(pdf_path),
                    "page": 2,
                    "prefer_image": True,
                    "max_side": 384,
                    "raw_rgba": True,
                },
            )
            assert img_hdr["ok"] is True
            assert img_hdr["kind"] == "image"
            assert img_hdr["format"] == "rgba8"
            w = int(img_hdr["width"])
            h = int(img_hdr["height"])
            assert 0 < max(w, h) <= 384
            assert len(img_bytes) == w * h * 4

            # 5. pdf_page fallback automático para página escaneada vazia
            auto_hdr, auto_bytes = _send_recv(
                sock,
                {
                    "token": token,
                    "cmd": "pdf_page",
                    "path": str(pdf_path),
                    "page": 2,
                    "prefer_image": False,
                    "allow_auto_image_fallback": True,
                    "max_side": 384,
                    "raw_rgba": True,
                },
            )
            assert auto_hdr["ok"] is True
            assert auto_hdr["kind"] == "image"
            assert auto_hdr["auto_scanned"] is True
            assert len(auto_bytes) == int(auto_hdr["width"]) * int(auto_hdr["height"]) * 4

            # 6. Indexação e busca FTS5 accent-insensitive
            idx_res, _ = _send_recv(
                sock,
                {
                    "token": token,
                    "cmd": "index_texts",
                    "replace": True,
                    "items": [
                        {
                            "source_id": "src_1",
                            "locator": "page:1",
                            "title": "Página 1",
                            "text": "Articulação mecânica na névoa densa",
                        }
                    ],
                },
            )
            assert idx_res["ok"] is True
            assert idx_res["indexed"] == 1

            srch_res, _ = _send_recv(
                sock,
                {"token": token, "cmd": "search_text", "query": "articulacao nevoa"},
            )
            assert srch_res["ok"] is True
            assert srch_res["count"] == 1
            assert srch_res["hits"][0]["source_id"] == "src_1"
            assert srch_res["hits"][0]["locator"] == "page:1"

            # 7. Shutdown limpo
            bye, _ = _send_recv(sock, {"token": token, "cmd": "shutdown"})
            assert bye["ok"] is True

        exit_code = proc.wait(timeout=3.0)
        assert exit_code == 0
    finally:
        if proc.poll() is None:
            proc.kill()
            proc.wait(timeout=2.0)


def test_extract_doc_does_not_import_pil_or_pypdf(tmp_path: Path) -> None:
    import ast

    source = SCRIPT_PATH.read_text(encoding="utf-8")
    tree = ast.parse(source)
    forbidden_roots = {"PIL", "Pillow", "pypdf"}
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            for alias in node.names:
                assert alias.name.split(".")[0] not in forbidden_roots
        elif isinstance(node, ast.ImportFrom) and node.module:
            assert node.module.split(".")[0] not in forbidden_roots

    pdf_path = _create_synthetic_pdf(tmp_path / "check_deps.pdf", ["Teste zero Pillow/pypdf"])
    out_png = tmp_path / "check_deps.png"
    probe_code = (
        "import importlib.util, sys; "
        f"spec = importlib.util.spec_from_file_location('extract_doc_probe', {str(SCRIPT_PATH)!r}); "
        "m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m); "
        f"assert m.run_inspect({str(pdf_path)!r})['ok']; "
        f"assert m.run_read({str(pdf_path)!r}, 'page:1', 1000)['ok']; "
        f"assert m.run_render({str(pdf_path)!r}, 'page:1', {str(out_png)!r}, 256)['ok']; "
        "assert 'PIL' not in sys.modules, 'PIL importado!'; "
        "assert 'pypdf' not in sys.modules, 'pypdf importado!'; "
        "print('CLEAN')"
    )
    proc = subprocess.run(
        [sys.executable, "-c", probe_code],
        check=False,
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    assert proc.returncode == 0, proc.stderr
    assert "CLEAN" in proc.stdout
    assert out_png.exists() and out_png.read_bytes().startswith(b"\x89PNG\r\n\x1a\n")
