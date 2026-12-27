---
name: hd4000-procedural-3d
description: >-
  Constraints and patterns for procedural 3D meshes, materials, page
  composition, and DeskBookRig under the strict Intel HD Graphics 4000
  (gl_compatibility) budget. Use this skill when modifying
  ProceduralMeshBakery, ProceduralTextureBakery, ProceduralMaterialFactory,
  ProceduralPageComposer, DeskBookRig, or scene lighting and instancing.
---

# 3D Procedural e Orçamento Intel HD Graphics 4000

## Arquivos-chave
- `core/render/procedural_mesh_bakery.gd` (`ProceduralMeshBakery`)
- `core/render/procedural_texture_bakery.gd` (`ProceduralTextureBakery`)
- `core/render/procedural_material_factory.gd` (`ProceduralMaterialFactory`)
- `core/render/procedural_page_composer.gd` (`ProceduralPageComposer`)
- `scenes/desk_book_rig.gd` (`DeskBookRig`)
- `scenes/shelf_block.gd` (`ShelfBlock`) e `scenes/library_void_scene.gd` (`LibraryVoidScene`)

## Orçamento de Iluminação e Cena
- Preservar estritamente `dynamic_light_count == 1` (apenas `_desk_light: OmniLight3D`).
- Zero `ReflectionProbe`, zero GI (`SDFGI`/`VoxelGI`), zero `SSR`/`SSAO`/`SSIL`, zero `volumetric_fog_*` e zero sombras dinâmicas extras.

## Texturas e Amostragem
- **Materiais procedurais padrão:** `<= 256×256` (`DEFAULT_TEX_SIZE` e `DeskBookRig.MATERIAL_TEX_SIZE`).
- **Páginas compostas (`ProceduralPageComposer`):** texto padrão `288×384` (clamp até `MAX_PAGE_DIM = 512`); imagem de PDF `<= 512×680` (`DEFAULT_PDF_IMAGE_PAGE_WIDTH` × `DEFAULT_PDF_IMAGE_PAGE_HEIGHT`).
- **Mipmaps + filtro anisotrópico:** gerar mipmaps em CPU (`generate_mipmaps(false)` em albedo/roughness/ORM e `generate_mipmaps(true)` em normal maps) e usar `BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC` / `filter_linear_mipmap_anisotropic` nos shaders.
- **Zero `COMPRESS_S3TC`** em qualquer `Image` procedural.
- **Thread safety:** no prewarm em `WorkerThreadPool`, executar apenas CPU (`Image` + `generate_mipmaps`), nunca `RenderingServer`/`ImageTexture` fora da main thread.

## Geometria, Instancing e `DeskBookRig`
- **MultiMesh:** livros em estantes e abas de post-its usam exclusivamente `MultiMeshInstance3D`. No `SHELF_BOOKS_MULTIMESH_SHADER_CODE`, ler `INSTANCE_CUSTOM`, `UV2.x` (AO assado) e `UV2.y` (máscara `0 = capa`, `1 = lombada`, `2 = page_edges`) — em `gl_compatibility`, `use_colors = false` entrega `COLOR = (0,0,0)` no fragment.
- **`DeskBookRig`:** reutilizar caches estáticos (`MESH_CACHE_LIMIT = 64`, quantização de 0,5 mm) para blocos abertos, capas, folha virando (`TURNING_LEAF_SHADER_CODE`) e calha central (`_center_gutter_mesh`); zero física 3D de folhear páginas.

## Contact AO Barata
- Usar sombra de contato unshaded por SDF (`get_contact_shadow_sdf_material` / `CONTACT_SHADOW_SDF_SHADER_CODE`, `depth_draw_never`) e AO assado em vértices/UV2 em vez de SSAO ou shadow casters adicionais.

## Verificação
1. Rodar a suíte headless via Windows CMD:
   ```cmd
   "%GODOT_BIN%" --headless --path . --script res://tests/test_runner.gd
   ```
   Confirmar aprovação de `TestProceduralMaterialFactory`, `TestProceduralMeshBakery`, `TestProceduralBookGeometry`, `TestProceduralOpticalFinish`, `TestProceduralPageComposer`, `TestLote21aRenderAndShelfCore`, `TestLote21bShelfBlockMultimesh`, `TestLote22DeskBookRig`, `TestLote31aReaderImageModeAndDeskSwitch` e `TestLote31dZoomAndMasterVolume`.
2. Executar o smoke test OpenGL 3.3 previsto no `AGENTS.md` e remover `_smoke_gl3.log`.
