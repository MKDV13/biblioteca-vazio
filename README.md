<div align="center">

<img src="icon.svg" alt="Biblioteca do Vazio" width="72" />

# Biblioteca do Vazio

Ambiente 3D tátil e diegético para consulta de acervos locais, construído em Godot 4.8 com renderização procedural leve em OpenGL 3.3.

[![Release v1.0.0](https://img.shields.io/badge/release-v1.0.0-b0824a?style=flat-square)](https://github.com/MKDV13/biblioteca-vazio/releases/latest)
[![Godot 4.8](https://img.shields.io/badge/Godot-4.8.stable-478cbf?style=flat-square)](https://godotengine.org/)
[![OpenGL 3.3](https://img.shields.io/badge/OpenGL-3.3%20%28gl__compatibility%29-3a5f4b?style=flat-square)](#referência-técnica)
[![Windows x64](https://img.shields.io/badge/plataforma-Windows%20x64-2b3038?style=flat-square)](#execução-rápida-windows-x64)
[![10 Idiomas](https://img.shields.io/badge/idiomas-10-6b5a2e?style=flat-square)](#visão-geral)
[![414/414 Testes](https://img.shields.io/badge/testes-414%2F414-2e6b4f?style=flat-square)](#referência-técnica)

🇧🇷 **Português** · 🇺🇸 [English](docs/README.en.md)

[Visão Geral](#visão-geral) · [Execução Rápida](#execução-rápida-windows-x64) · [Controles](#controles-e-atalhos) · [Referência Técnica](#referência-técnica) · [Créditos & Licença](#créditos--licença)

</div>

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/screenshots/void_desk.png" alt="Mesa iluminada pelo abajur com estantes emergindo no modo Vazio Puro" width="100%" /><br />
      <sub><strong>Modo Vazio</strong> — mesa iluminada pelo abajur com estantes emergindo no vazio puro.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/hero_desk.png" alt="Mesa iluminada pelo abajur com estantes circulares e galeria Taygeta ao fundo" width="100%" /><br />
      <sub><strong>Galeria Taygeta</strong> — progressão arquitetônica circular ao redor da mesa.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/screenshots/clock_scroll.png" alt="Relógio de tambor em latão com pergaminho retrátil de estatísticas aberto" width="100%" /><br />
      <sub><strong>Relógio de tambor em latão</strong> — hora real do sistema com pergaminho retrátil de estatísticas.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/reading_3d_or_2d.png" alt="Livro apócrifo aberto sobre a mesa com texto editorial e diagrama procedural" width="100%" /><br />
      <sub><strong>Leitura 3D na mesa</strong> — páginas procedurais com tipografia bitmap, ilustrações e post-its físicos.</sub>
    </td>
  </tr>
</table>

---

## Visão Geral

- **Ambiente 3D tátil e diegético:** estantes convocadas sob demanda em planta circular (`ShelfBlock` via `MultiMeshInstance3D`), progressão arquitetônica de *Vazio Puro* até a *Biblioteca de Taygeta* (2, 5 e 10 andares), mesa iluminada por abajur com inércia térmica do filamento, atril articulado, chave física Texto/Imagem, blocos de post-it arrastáveis e pilha de livros recentes.
- **Leitura 3D e Leitor 2D:** livros encadernados na mesa e fichas em modo folha solta 3D (frente/verso com troca animada), além do Leitor 2D (`BookReaderPanel`) com três temas (*Papel Marfim*, *Sépia Noturno* e *Alto Contraste*), modo foco, foley de virada de página, controle de largura de coluna/fonte e post-its exportáveis em `.md`.
- **Acervo local e formatos suportados:** catálogo em três camadas (`sources` → `anchors` → projeções dinâmicas puras) com carregamento de mídia sob demanda para arquivos `.txt`, `.md`, `.csv`, `.json`, imagens (`.png`, `.jpg`, `.jpeg`, `.webp`), pacotes `.zip` do Notion e extração opcional de `.pdf`, `.docx`, `.xlsx`, `.xlsm` e `.pptx` via `sidecar/` Python local. O primeiro boot abre o exemplo somente leitura em `res://data/sample_library.json`; alterações do usuário são gravadas em `user://library.json`.
- **Esponja de Menger e Apócrifos:** modo exploratório procedural (`MengerSpongeRig`) com pulso acústico, 5 tipos de anomalia e 8 relíquias (5 fichas soltas, diapasão de latão, lupa âmbar e códice do sub-acervo) exibidas na mesa/pedestal com texto 3D. Catálogo paralelo de 16 volumes apócrifos (8 embutidos + 8 em `data/apocrypha_dreams.json`) com ilustrações procedurais, 3 níveis de intensidade psicológica e 8 filtros individuais de fobias/gatilhos.
- **Áudio 100% PCM procedural:** toda a sonorização é sintetizada em tempo real por `VoidAudioPlayer` (`MIX_RATE = 22050`), sem arquivos `.wav` ou `.ogg` externos — inclui 3 humores atmosféricos (*Vigília Âmbar*, *Chuva Fria* e *Silêncio Puro*), foley de mesa e páginas, passos 3D, diapasão de latão e tique-taque espacial do relógio.
- **Relógio de tambor em tempo real:** `DeskClockRig` acompanha a hora do sistema e desenrola um pergaminho lateral retrátil com tempo total de uso, primeira abertura, obras abertas (total e únicas), páginas viradas, post-its criados e progresso na Esponja de Menger (`LibraryStatsStore`).
- **10 idiomas ao vivo:** troca imediata nas configurações entre `pt_br`, `en`, `es`, `de`, `fr`, `it`, `pl`, `ru`, `tr` e `uk`, cobrindo interface, erros de catálogo/mídia, relíquias e os 16 livros apócrifos.

---

## Execução Rápida (Windows x64)

1. Baixe `BibliotecaDoVazio-v1.0.0-win64.zip` e `SHA256SUMS.txt` na página da [última release (`v1.0.0`)](https://github.com/MKDV13/biblioteca-vazio/releases/latest).
2. Extraia o arquivo `.zip` em uma pasta de sua preferência mantendo `BibliotecaDoVazio.exe` e `BibliotecaDoVazio.pck` no mesmo diretório.
3. Execute `BibliotecaDoVazio.exe`.

> [!WARNING]
> **Windows SmartScreen & Verificação de Integridade**
>
> O executável da `v1.0.0` não possui certificado digital pago de assinatura de código; por isso, o Windows SmartScreen pode exibir o aviso *"O Windows protegeu o computador"*. Antes de abrir, confira o hash SHA-256 do `.zip` no Windows CMD contra o arquivo `SHA256SUMS.txt` anexado na release:
>
> ```cmd
> certutil -hashfile BibliotecaDoVazio-v1.0.0-win64.zip SHA256
> type SHA256SUMS.txt
> ```
>
> Hash esperado para `BibliotecaDoVazio-v1.0.0-win64.zip`:
> `08e47d84e62da669c43e8574199bc54a285f3c9e466f9e25a6f31e151b8c3f5b`

**Sidecar opcional (PDF / Office):** para importar e ler `.pdf`, `.docx`, `.xlsx`, `.xlsm` e `.pptx`, mantenha a pasta `sidecar\` junto ao executável com Python 3 instalado e as dependências de `sidecar\requirements.txt`:

```cmd
pip install -r sidecar\requirements.txt
```

Dependências declaradas: `pypdfium2`, `python-docx`, `openpyxl` e `python-pptx`. Formatos `.txt`, `.md`, `.csv`, `.json`, imagens e `.zip` do Notion funcionam nativamente sem Python.

---

## Controles e Atalhos

### Exploração 3D

| Tecla / Ação | Função |
| :--- | :--- |
| `WASD` | Caminhar pelo vazio / corredores da Esponja de Menger |
| `Tab` | Alternar entre modo olhar (mira travada) e cursor livre |
| `Botão Dir.` | Girar câmera (no modo cursor) ou zoom (no modo andar) |
| `Scroll` / `Z` | Zoom óptico gradual (scroll) ou segurar (`Z`) |
| `Clique` / `E` | Pegar livro, pousar na mesa ou interagir com objetos |
| `Q` | Erguer ou recolher estantes |
| `R` | Retornar rapidamente à mesa |
| `F` | Acionar pulso acústico (dentro da Esponja de Menger) |
| `Ctrl+K` | Busca global e ações rápidas (`/` comandos, `#tag` filtros) |
| `M` | Abrir gerenciador de acervo |
| `Esc` | Fechar modal ativo / abrir menu de pausa |
| `F1` | Mostrar ou ocultar painel de ajuda e atalhos |

### Mesa de Leitura

| Tecla / Ação | Função |
| :--- | :--- |
| `L` | Acender ou apagar o abajur |
| `T` | Puxar ou recuar o atril de leitura |
| `Clique páginas` / `←` `→` | Virar folha no livro 3D ou trocar folha solta |
| `Centro / vinco` | Abrir livro atual no Leitor 2D |
| `Abas post-it` | Saltar direto à página marcada |
| `Blocos de cor` | Clique: anotar e abrir leitor · Arraste: reposicionar na mesa |
| `Pilha recentes` | Reabrir os últimos livros consultados |
| `Relógio de tambor` | Clique / `E` para desenrolar ou recolher o pergaminho de estatísticas |

### Leitor 2D

| Tecla / Ação | Função |
| :--- | :--- |
| `PageUp` / `←` | Página anterior |
| `PageDown` / `→` | Próxima página |
| `+` / `-` | Aumentar ou reduzir zoom (modo imagem) |
| `F` | Alternar modo foco |
| `Ctrl+S` | Salvar post-it selecionado |
| `Esc` | Cancelar arrasto de post-it ou fechar leitor |

---

## Referência Técnica

<details>
<summary><strong>1. Arquitetura e Estrutura do Repositório</strong></summary>

O projeto segue separação estrita em **3 camadas** de dados: `sources` (origens fechadas) → `anchors` (`source_id` + `locator`, tags normalizadas em lowercase sem `#`, `meta`) → projeções dinâmicas puras de estantes. Todo módulo em `core/` estende `RefCounted` e não referencia `Node`, `SceneTree` ou UI; cenas e painéis leem apenas `CatalogRepository` (`schema_version: "1.0.0"`).

```text
biblioteca-vazio/
├── core/
│   ├── adapters/       # Importadores (.txt/.md/.csv/.json, pastas, Notion .zip, sidecar PDF/Office) e exportador .md
│   ├── data/           # CatalogRepository, stores atômicos (leitura, apócrifos, Menger, stats), Localization e mídia sob demanda
│   ├── queries/        # Projeções puras de estantes, busca, micro-física, atmosfera, Esponja de Menger e Taygeta
│   ├── render/         # Fábricas procedurais de malha, textura, material, páginas bitmap, ilustrações e DeskShadowConfig
│   └── services/       # UpdateChecker (consulta à API de releases do GitHub)
├── scenes/             # LibraryVoidScene, DeskBookRig, DeskClockRig, ShelfBlock, TaygetaArchitectureRig, MengerSpongeRig, VoidAudioPlayer
├── shaders/shadows/    # Shaders analíticos GL 3.3 (desk_area_shadow.gdshaderinc, void_floor_shadow.gdshader, dais_shadow_multiply.gdshader)
├── ui/                 # DeskHud, BookReaderPanel, CommandPalette, LibraryManager, ImportDialog, Settings, Help, Pause, Preview
├── data/               # sample_library.json, sample_sources/, apocrypha_dreams.json e 10 locales em i18n/ (+ overlays apocrypha/)
├── sidecar/            # extract_doc.py (daemon opcional Python para PDF/DOCX/XLSX/XLSM/PPTX) e testes pytest
├── tests/              # test_runner.gd e suítes headless (414 testes)
└── docs/               # README.en.md e capturas de tela (docs/screenshots/)
```

| Módulo principal | Responsabilidade |
| :--- | :--- |
| `core/data/catalog_repository.gd` | Validação de schema `1.0.0`, normalização de tags e gravação atômica `.tmp`/`.bak`. |
| `core/data/on_demand_media_loader.gd` | Leitura paginada sob demanda (página atual ±1 vizinha no Leitor 2D, liberação ao fechar). |
| `core/render/desk_shadow_config.gd` | Empacotamento de até `20` casters analíticos pequenos da mesa para os shaders. |
| `scenes/desk_book_rig.gd` | Livro 3D articulado (capa, vinco, páginas arqueadas, abas) e modo folha solta frente/verso. |
| `scenes/desk_clock_rig.gd` | Relógio de tambor em latão com ponteiros em tempo real e pergaminho `Label3D` retrátil. |
| `scenes/menger_sponge_rig.gd` | Geometria recursiva, shader de pulso acústico, anomalias e nichos de relíquias. |
| `scenes/void_audio_player.gd` | Motor de síntese PCM em tempo real com cache sob demanda e pool espacial 3D. |
| `core/adapters/sidecar_runner.gd` | Comunicação sob demanda com `sidecar/extract_doc.py` (daemon local e limpeza de temporários). |

</details>

<details>
<summary><strong>2. Engenharia OpenGL 3.3 / Intel HD Graphics 4000 & Áudio PCM</strong></summary>

- **Renderizador obrigatório:** `gl_compatibility` (OpenGL 3.3 / ANGLE D3D11), sem Vulkan, `Forward+`, `Mobile`, `SDFGI`, `VoxelGI`, `SSR`, `SSAO`, `SSIL`, `volumetric_fog_*` ou `ReflectionProbe`.
- **Orçamento de luz e instâncias:** exatamente **1** `OmniLight3D` dinâmica (com inércia térmica do filamento no abajur), livros/lombadas/abas/poeira/arquitetura em `MultiMeshInstance3D` e névoa tradicional (`fog_enabled`).
- **Sombras analíticas em shader:** `shaders/shadows/desk_area_shadow.gdshaderinc`, `void_floor_shadow.gdshader` e `dais_shadow_multiply.gdshader` projetam sombras suaves do tampo/pés da mesa (disco de Vogel com 8 amostras), Contact AO barata e até `MAX_SMALL_DESK_CASTERS = 20` objetos pequenos sobre o tampo (blocos de post-it, chave, relógio, fichas, códice, diapasão, lupa e carta).
- **Zero assets externos proibidos:** projeto 100% procedural (~1 MB no código/recursos), sem fontes TTF externas (tipografia 3D bitmap em `ProceduralPageComposer` / `BitmapTypography`), sem bancos `.wav`/`.ogg` externos e sem `COMPRESS_S3TC` em recursos.
- **DSP procedural (`VoidAudioPlayer`):** síntese PCM a `MIX_RATE = 22050` com filtragem TPT SVF e passa-baixa de 2 polos anti-fadiga, ganho de compensação `+6.0 dB` (`MASTER_GAIN_BOOST_DB`) e `AudioEffectLimiter` no barramento master.
- **Persistência atômica:** `CatalogRepository.write_text_file_atomic()` grava em `.tmp`, faz `flush()`, rotaciona backup `.bak` e só então promove o arquivo final, com recuperação automática em caso de JSON vazio ou corrompido.

</details>

<details>
<summary><strong>3. Desenvolvimento, Testes (414/414) e Build Local</strong></summary>

Requisitos locais: **Godot `4.8.stable`** (executável console no Windows CMD) e, opcionalmente, **Python 3** com `sidecar\requirements.txt` / `sidecar\requirements-dev.txt`.

```cmd
set "GODOT_BIN=C:\Users\Matheus\Desktop\Godot_v4.8-stable_win64_console.exe"

:: Reimportar recursos e class_name
"%GODOT_BIN%" --headless --path . --import

:: Suíte headless completa (414/414)
"%GODOT_BIN%" --headless --path . --script res://tests/test_runner.gd
echo EXIT_CODE=%ERRORLEVEL%

:: Smoke OpenGL 3.3 (verifica [BOOT_OK] e ausência de erros críticos)
"%GODOT_BIN%" --path . --fixed-fps 60 --quit-after 180 res://scenes/main.tscn > _smoke_gl3.log 2>&1
findstr /C:"[BOOT_OK]" _smoke_gl3.log
findstr /C:"CrashHandlerException" /C:"SCRIPT ERROR" /C:"ERROR:" /C:"Parse Error" _smoke_gl3.log
del /f /q _smoke_gl3.log

:: Testes do sidecar Python (opcional)
pytest sidecar\tests

:: Export local Windows x64 (usa export_presets.cfg)
"%GODOT_BIN%" --headless --path . --export-release "Windows Desktop" dist\windows\BibliotecaDoVazio.exe
```

O painel de depuração (`F9`) permanece bloqueado em builds de release; só é habilitado em builds de debug, no editor ou explicitamente com `-- --admin-panel`.

</details>

---

## Créditos & Licença

Desenvolvido por **Matheus Kennedy Duarte Vieira** ([MKDV13](https://github.com/MKDV13)) — [`MKDV13/biblioteca-vazio`](https://github.com/MKDV13/biblioteca-vazio) (`v1.0.0`).

Distribuído sob a licença [MIT](LICENSE).
