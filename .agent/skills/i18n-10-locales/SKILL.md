---
name: i18n-10-locales
description: >-
  Guidelines and validation workflow for managing the 10 active locales,
  Localization.t() calls, 16 apocryphal book translation overlays, and 5x7
  glyph coverage in biblioteca-vazio. Use this skill when adding, editing,
  or auditing UI strings, data/i18n JSON files, apocrypha translations, or
  ApocryphaPageRenderer glyph mappings.
---

# i18n em 10 Idiomas e Glifos 5×7

## Arquivos-chave
- `core/data/localization.gd` (`Localization`, `DEFAULT_LOCALE = "pt_br"`)
- `data/i18n/*.json` — 10 arquivos: `pt_br`, `en`, `es`, `ru`, `de`, `fr`, `it`, `pl`, `uk`, `tr`
- `core/data/apocrypha_catalog.gd` (`ApocryphaCatalog`) + `data/apocrypha_dreams.json` (8 built-in + 8 externos = 16 livros)
- `data/i18n/apocrypha/*.json` — 9 overlays (`pt_br` é canônico e não possui arquivo de overlay)
- `core/render/apocrypha_page_renderer.gd` (`ApocryphaPageRenderer`) e `core/render/procedural_page_composer.gd` (`GLYPH_5X7`)

## Regras de `Localization.t(...)`
- Resolver todo texto visível de UI via `Localization.t("chave", {"param": valor})`, sem strings hardcoded.
- Fallback determinístico: locale ativo → `pt_br` → chave crua.
- `Localization.normalize_locale()` converte `-` para `_` em lowercase e retorna `pt_br` se não suportado.

## Paridade 100% em `data/i18n/*.json`
- Manter exatamente o mesmo conjunto de chaves que `pt_br.json` em todos os 10 arquivos.
- Nenhum valor pode ser vazio ou composto apenas de espaços.
- Preservar conjunto idêntico de `{placeholders}` (`\{[a-zA-Z0-9_]+\}`) em cada chave nos 10 arquivos.
- `ru.json` e `uk.json` devem conter caracteres cirílicos.

## Estrutura de `data/i18n/apocrypha/*.json` (16 livros)
- Caminho: `res://data/i18n/apocrypha/<locale>.json` para os 9 locales != `pt_br`.
- Schema obrigatório:
  - `locale`: código normalizado do idioma.
  - `categories`: `history`, `curiosities`, `events`, `misc` — cada rótulo **deve** começar com `"Ø · "` (em `ru`/`uk`, conter cirílico).
  - `books`: dicionário com exatamente os 16 IDs canônicos (`title`, `subtitle`, `series_label` quando existir no canônico, `pages` com mesma contagem de páginas contendo `heading`, `body` não vazios e `footnote`).
- **Nunca** traduzir ou alterar metadados/gatilhos canônicos: `id`, `category`, `series_id`, `series_order`, `diagram`, `on_open_event_id`, `on_last_page_event_id`, `on_last_page_action`, `ambient_reading_profile`.

## Auditoria de Glifos `5×7` (`ApocryphaPageRenderer`)
- A renderização normaliza caracteres via `PTBR_CHAR_NORMALIZE_MAP`, consulta `EXTRA_GLYPHS_5X7` (27 cirílicos dedicados + `Ø`, `·`, `~`, `^`, `¡`, `¿`, `%`) e depois `ProceduralPageComposer.GLYPH_5X7`.
- Qualquer caractere novo introduzido em títulos, subtítulos, séries, categorias, páginas ou chaves `apocrypha.*` deve retornar `true` em `ApocryphaPageRenderer.has_glyph(ch)` sem cair no fallback `"."`.
- Para novos caracteres latinos estendidos, mapear em `PTBR_CHAR_NORMALIZE_MAP`; para novos glifos distintos (ex.: cirílico sem homóglifo latino), adicionar bitmap `5×7` em `EXTRA_GLYPHS_5X7`.

## Verificação
1. Rodar a suíte headless via Windows CMD:
   ```cmd
   "%GODOT_BIN%" --headless --path . --script res://tests/test_runner.gd
   ```
2. Confirmar aprovação de `TestLote30aI18nCoreAndUi` (`tests/test_lote30a_i18n_core_and_ui.gd`) e `TestLote30bApocryphaI18nAndGlyphs` (`tests/test_lote30b_apocrypha_i18n_and_glyphs.gd`).
