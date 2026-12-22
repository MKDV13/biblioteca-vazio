# AGENTS.md — Biblioteca (`biblioteca-vazio`)

## 1. Ambiente e Ferramentas
- **Engine:** Godot `4.8.stable` (GDScript 2.0, sem `.NET`/C#).
- **Renderizador obrigatório:** `gl_compatibility` (Compatibilidade — OpenGL 3.3 / ANGLE D3D11).
- **Sistema operacional / Terminal:** Windows com **CMD exclusivamente** (proibido bash/Linux e PowerShell).
- **Fora de escopo no MVP:** Export Templates, Blender, plugins/addons de terceiros, extensões experimentais de PDF.

## 2. Invariantes de Hardware (Intel HD Graphics 4000 / Ivy Bridge)
- **Obrigatório:**
  - Manter o projeto em `gl_compatibility`.
  - Usar `MultiMeshInstance3D` para livros, lombadas e elementos repetidos em quantidade.
  - Máximo de **1 a 2 luzes** dinâmicas ativas na cena (ex.: luz quente na mesa + preenchimento simples).
  - Usar apenas névoa tradicional do `Environment` (`fog_enabled`).
  - Usar geometria primitiva procedural durante o *greyboxing*.
  - Carregamento sob demanda de mídia: nunca carregar páginas/scans como texturas 3D em todas as estantes; ao abrir um livro no leitor 2D, carregar apenas a página atual e no máximo 1 vizinha antes/depois, liberando referências ao fechar.
- **Estritamente proibido:**
  - Vulkan, `Forward+`, `Mobile`, `SDFGI`, `VoxelGI`, `SSR`, `SSAO`, `SSIL`, névoa volumétrica (`volumetric_fog_*`), glow/bloom pesado ou sombras dinâmicas em múltiplas estantes/luzes.
  - Física 3D de folhear páginas no MVP.

## 3. Arquitetura de Dados (3 Camadas Desacopladas)
1. **`sources` (Camada 1):** objetos fechados de origem (cadernos escaneados, pastas de imagens, exports do Notion, etc.). Nunca misturados com estado visual 3D.
2. **`anchors` (Camada 2):** marcadores ("post-its") apontando para um ponto exato de uma `source` via `source_id` + `locator`, com `tags` normalizadas em lowercase (sem `#` armazenado) e dicionário `meta` flexível por domínio.
3. **Estantes dinâmicas (Camada 3):** projeções puras sobre `sources` + `anchors`. Nunca duplicam dados; preservam sempre `source_id` e `locator` originais.

- **Contrato único:** cenas 3D e UI leem apenas `CatalogRepository` (`schema_version: "1.0.0"`), nunca fazem parsing direto de JSON/CSV/ZIP/pastas crus.
- **Persistência:** exemplo somente leitura em `res://data/sample_library.json`; catálogo gravável em `user://library.json` (preparado para futura troca por SQLite atrás de `CatalogRepository`).
- **Agnosticismo de mídia:** UI e cenas não podem acoplar chaves fixas a um único tipo de mídia; cadernos, sonhos e prints usam o mesmo contrato `source` + `anchor` + `tags`.

## 4. Padrões de Código (GDScript 2.0)
- **Tipagem estrita obrigatória:** tipar `var`, parâmetros, retornos (`-> void`, `-> Array[T]`) e sinais.
- **Separação de camadas:** tudo em `core/` estende `RefCounted` e **não pode** importar/referenciar `Node`, cenas, `SceneTree` ou UI.
- **Montagem procedural:** preferir criação de nós/malhas por código no *greyboxing*, mantendo `.tscn` mínimos.
- **Falha explícita (zero falha silenciosa):** arquivo ausente, JSON inválido, `schema_version` incompatível ou falha ao carregar imagem deve retornar erro estruturado e exibir fallback visível na UI.
- **Código limpo:** sem código morto, sem exemplos não usados, sem misturar parsing de dados com animação/`Tween`/3D.

## 5. Validação Headless (Windows CMD)
Sempre executar após clonar ou criar/alterar `class_name` (atualiza `.godot/` e sidecars `.uid`):
```cmd
godot --headless --path . --import
```
Executar suíte de testes:
```cmd
godot --headless --path . --script res://tests/test_runner.gd
echo EXIT_CODE=%ERRORLEVEL%
```
- O runner (`res://tests/test_runner.gd`) **deve** estender `SceneTree`, contabilizar `passed` e `failed` explicitamente e encerrar com `quit(1 if failed > 0 else 0)`.
- **Proibido** usar `assert()` nu como mecanismo de falha de teste (não garante código de saída não-zero e pode travar o processo headless em builds debug).
- Em smoke tests de cena (`--scene`), redirecionar stdout/stderr para log e verificar ausência de `SCRIPT ERROR` e `ERROR:` via `findstr`.

## 6. Regra de Lotes Fechados
- Trabalhar exclusivamente nos arquivos declarados no lote ativo.
- Proibido antecipar código de lotes futuros, alterar arquivos fora do lote ou propor refatorações especulativas.
- Ao concluir qualquer lote, reportar: arquivos tocados, saída dos testes headless (incluindo `EXIT_CODE`) e `git status --short`.