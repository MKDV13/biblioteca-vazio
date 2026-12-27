# AGENTS.md — Biblioteca (`biblioteca-vazio`)

## 1. Stack e Baseline Atual (Lote 31D)
- **Engine:** Godot `4.8.stable` (GDScript 2.0 com tipagem estrita obrigatória; sem `.NET`/C#).
- **Renderizador obrigatório:** `gl_compatibility` (OpenGL 3.3 / ANGLE D3D11).
- **Perfil do projeto:** 100% procedural (~1 MB), sem Export Templates, Blender, addons de terceiros ou extensões experimentais de PDF no MVP.
- **Testes:** **305** testes headless em `res://tests/test_runner.gd`.
- **Localização:** **10 idiomas ativos** — `pt_br`, `en`, `es`, `ru`, `de`, `fr`, `it`, `pl`, `uk`, `tr`.
- **Terminal obrigatório:** **Windows CMD exclusivamente** (proibido bash/Linux e PowerShell).
- **Arquitetura de dados (3 camadas):** `sources` (origens fechadas) -> `anchors` (`source_id` + `locator`, `tags` lowercase sem `#`, `meta`) -> estantes dinâmicas puras. Cenas e UI leem apenas `CatalogRepository` (`schema_version: "1.0.0"`); `core/` estende `RefCounted` e não referencia `Node`, `SceneTree` ou UI. Exemplo somente leitura em `res://data/sample_library.json`; catálogo gravável em `user://library.json`. Falhas de arquivo/JSON/schema/imagem devem retornar erro estruturado e fallback visível.

## 2. Orçamento Rígido — Intel HD Graphics 4000
- **Luzes:** exatamente **1** `OmniLight3D` dinâmica (`dynamic_light_count == 1`).
- **Obrigatório:** `MultiMeshInstance3D` para livros/lombadas/abas, névoa tradicional (`fog_enabled`) e carregamento sob demanda de mídia (no leitor 2D: página atual ±1 vizinha, liberando ao fechar).
- **Proibido:** Vulkan, `Forward+`, `Mobile`, `SDFGI`, `VoxelGI`, `SSR`, `SSAO`, `SSIL`, `volumetric_fog_*`, `ReflectionProbe`, bloom/glow pesado, sombras dinâmicas em múltiplas luzes e física 3D de folhear páginas.
- **Zero assets proibidos:** zero `COMPRESS_S3TC`, zero fontes TTF externas, zero `.wav`/`.ogg` externos.
- **Qualidade e teardown:** zero nós órfãos no teardown e zero `assert()` nu em testes (suítes `RefCounted` retornam `bool` + `printerr`; `res://tests/test_runner.gd` estende `SceneTree` e encerra com `quit(1 if _failed > 0 else 0)`).

## 3. Fluxo Obrigatório de Validação (Windows CMD, 1 comando por linha)
```cmd
set "GODOT_BIN=C:\Users\Matheus\Desktop\Godot_v4.8-stable_win64_console.exe"
```
Reimport (após clonar ou criar/alterar `class_name`):
```cmd
"%GODOT_BIN%" --headless --path . --import
```
Suíte headless:
```cmd
"%GODOT_BIN%" --headless --path . --script res://tests/test_runner.gd
echo EXIT_CODE=%ERRORLEVEL%
```
Smoke OpenGL 3.3 (verificar `[BOOT_OK]` e zero `CrashHandlerException`/`SCRIPT ERROR`/`ERROR:`/`Parse Error`, removendo o log temporário):
```cmd
"%GODOT_BIN%" --path . --fixed-fps 60 --quit-after 180 res://scenes/main.tscn > _smoke_gl3.log 2>&1
findstr /C:"[BOOT_OK]" _smoke_gl3.log
findstr /C:"CrashHandlerException" /C:"SCRIPT ERROR" /C:"ERROR:" /C:"Parse Error" _smoke_gl3.log
del /f /q _smoke_gl3.log
```
Encerramento obrigatório:
```cmd
git -c core.fsmonitor=false status --short
```

## 4. Regra de Escopo Fechado
- Trabalhar exclusivamente nos arquivos declarados no lote ativo; proibido antecipar lotes futuros ou fazer refatorações especulativas.
- Sempre inspecionar os testes relacionados antes de editar código.
- Ao concluir qualquer lote, reportar: arquivos tocados, saída dos testes headless (incluindo `EXIT_CODE`) e `git -c core.fsmonitor=false status --short`.

## 5. Skills Disponíveis (`.agent/skills/`)
- `i18n-10-locales` (`.agent/skills/i18n-10-locales/SKILL.md`): regras de `Localization.t(...)`, paridade de chaves/`{placeholders}` nos 10 `data/i18n/*.json`, overlays dos 16 livros em `data/i18n/apocrypha/*.json` e auditoria de glifos `5×7` em `ApocryphaPageRenderer`.
- `procedural-audio-dsp` (`.agent/skills/procedural-audio-dsp/SKILL.md`): síntese PCM em `VoidAudioPlayer` (`MIX_RATE = 22050`), filtros TPT SVF + 2-pole LP anti-fadiga, proibição de senoides puras/ruído cru e preservação de `+6.0 dB` + limiter.
- `hd4000-procedural-3d` (`.agent/skills/hd4000-procedural-3d/SKILL.md`): padrões de `ProceduralMeshBakery`, `ProceduralMaterialFactory`, `ProceduralPageComposer` e `DeskBookRig` (limites de textura, anisotrópico sem S3TC, Contact AO barata e `dynamic_light_count == 1`).
