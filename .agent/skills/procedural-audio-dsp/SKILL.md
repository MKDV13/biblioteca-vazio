---
name: procedural-audio-dsp
description: >-
  Rules and verification checks for procedural PCM audio synthesis in
  VoidAudioPlayer (MIX_RATE 22050, TPT SVF and 2-pole lowpass filtering,
  fatigue control, gain staging, and limiter safety). Use this skill when
  creating, modifying, or debugging sound effects, ambience, or volume logic
  in scenes/void_audio_player.gd.
---

# Áudio Procedural e DSP (`VoidAudioPlayer`)

## Arquivos-chave
- `scenes/void_audio_player.gd` (`VoidAudioPlayer`)
- Testes: `tests/test_lote29d_procedural_audio_overhaul.gd`, `tests/test_lote29e_remaining_dsp_polish.gd`, `tests/test_lote29f_audio_comfort_and_breath.gd`, `tests/test_lote31d_zoom_and_master_volume.gd`

## Invariantes de Síntese
- `MIX_RATE = 22050`, PCM 16-bit (`AudioStreamWAV.FORMAT_16_BITS`), zero `.wav`/`.ogg` externos.
- Passar toda frequência por `clamp_nyquist_hz(freq_hz, MIX_RATE)` (`MAX_NYQUIST_RATIO = 0.45`).
- Codificar toda amostra com `_encode_safe_s16(...)` (proteção contra `NaN`/`INF`).
- Manter DC offset `< 0.02`, fade nas bordas (`<= 0.02` em amplitude) e normalização via `_finalize_safe_psych_pcm(...)` (pico `<= 0.65` nos cues de conforto de leitura/ambiente).
- Prewarm assíncrono em `WorkerThreadPool` com encerramento determinístico (`_shutdown_prewarm`) e liberação de nós/streams em `_exit_tree()` e `NOTIFICATION_PREDELETE`.

## Filtros e Anti-Fadiga
- Usar **TPT SVF** para formantes orgânicos e faixas de ruído moldadas (ex.: papel em `_synthesize_psych_whisper_paper_pcm`, atrito stick-slip em `_synthesize_psych_heavy_scrape_pcm`, respiração natural em `_synthesize_psych_eerie_exhale_pcm`, recuo em `_synthesize_watcher_retreat_pcm`).
- Usar **biquad bandpass** (`_compute_biquad_bp_coeffs`) para ressonância mecânica de corpo (ex.: interruptor da luminária).
- Aplicar **2-pole lowpass** (`_apply_two_pole_lowpass`, cortes típicos `1550..2100 Hz`) em sinais com ruído/atrito para manter energia estridente `> 3 kHz` abaixo de `0.22` do RMS total.

## Proibições Estritas
- **Proibido** usar senoides puras dominando cliques mecânicos ou sons de lâmpada (`_synthesize_lamp_switch_pcm`, `_synthesize_lamp_crackle_pcm`, `_synthesize_lamp_power_cut_pcm`) — compor com transientes de ruído filtrado, biquad de corpo e micro-arcos; pings metálicos ou hum de rede apenas em nível mínimo amortecido.
- **Proibido** usar ruído branco cru sem modelagem espectral e sem corte de agudos.

## Cadeia de Ganho e Proteção
- Preservar `MASTER_GAIN_BOOST_DB = 6.0` em `_get_master_volume_db()`.
- Preservar teto `MAX_EFFECTIVE_VOLUME_DB = -1.0` e silêncio `SILENT_MASTER_VOLUME_DB = -80.0` (quando `_master_volume <= 0.001`) em `_compute_effective_volume_db(...)`.
- Preservar `AudioEffectLimiter` no bus Master (`ceiling_db = -0.6`, `threshold_db = -2.0`, `soft_clip_db = 2.0`) quando não headless, com remoção limpa em `_exit_tree()`.

## Verificação
1. Rodar a suíte headless via Windows CMD:
   ```cmd
   "%GODOT_BIN%" --headless --path . --script res://tests/test_runner.gd
   ```
2. Confirmar aprovação de `TestLote29dProceduralAudioOverhaul`, `TestLote29eRemainingDspPolish`, `TestLote29fAudioComfortAndBreath` e `TestLote31dZoomAndMasterVolume`.
