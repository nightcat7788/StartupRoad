#!/usr/bin/env python3
"""
ZGC V2 Commercial-Grade 5-Era BGM Composer (Pure Python Stdlib + FFmpeg Vorbis)
================================================================================
Generates 5 stereo 44.1kHz ~120s seamlessly looping OGG tracks for:
  - bgm_1980s.ogg : Warm Rhodes electric piano & retro brass pentatonic
  - bgm_1990s.ogg : Crisp FM crystal keys & urban city-pop synth
  - bgm_2000s.ogg : Transparent glass acoustic guitar arp & lush string pad
  - bgm_2010s.ogg : Modern mobile cloud pluck & deep warm sub-pad
  - bgm_2020s.ogg : Sci-fi symphonic widescreen pad & pulsing compute timbre

Structure per track (6 distinct sections, ~115-122 seconds):
  Intro -> A -> B -> Bridge/Solo -> A' -> Coda  (seamless tail-wrapped loop)

Dependencies: Python 3.10+ standard library only + FFmpeg (libvorbis).
"""

from __future__ import annotations

import array
import concurrent.futures
import math
import os
import random
import shutil
import subprocess
import sys
import tempfile
import time
import wave
from pathlib import Path
from typing import Callable

SR: int = 44100
TAU: float = math.tau
TARGET_RMS_DB: float = -14.5
TARGET_RMS_LIN: float = 10.0 ** (TARGET_RMS_DB / 20.0)

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_FFMPEG_PATHS = [
    str(REPO_ROOT / ".tools" / "ffmpeg" / "ffmpeg-9.1-full_build" / "bin" / "ffmpeg.exe"),
    "ffmpeg",
]


def find_ffmpeg() -> str:
    env_ff = os.environ.get("FFMPEG_BIN", "").strip()
    if env_ff and Path(env_ff).exists():
        return env_ff
    for cand in DEFAULT_FFMPEG_PATHS:
        if Path(cand).exists():
            return cand
        found = shutil.which(cand)
        if found:
            return found
    raise FileNotFoundError("ffmpeg executable not found; set FFMPEG_BIN or install ffmpeg.")


def midi_to_hz(note: int) -> float:
    return 440.0 * (2.0 ** ((note - 69) / 12.0))


def note_name_to_midi(name: str) -> int:
    """Convert e.g. 'C4', 'F#3', 'Bb5' to MIDI note number."""
    pcs = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    base = pcs[name[0].upper()]
    idx = 1
    if len(name) > idx and name[idx] in ("#", "b"):
        base += 1 if name[idx] == "#" else -1
        idx += 1
    octave = int(name[idx:])
    return (octave + 1) * 12 + base


def pan_gains(pan: float) -> tuple[float, float]:
    """Constant-power stereo panning; pan in [-1.0 (L), +1.0 (R)]."""
    ang = (max(-1.0, min(1.0, pan)) + 1.0) * 0.25 * math.pi
    return math.cos(ang), math.sin(ang)


# ==============================================================================
# Pre-baked Timbre Synthesis (Cached per unique note/duration for high speed)
# ==============================================================================

def _render_voice_mono(timbre: str, freq: float, dur_s: float) -> array.array:
    """Synthesize a single expressive mono note buffer at 44.1kHz."""
    n = max(64, int(round(dur_s * SR)))
    out = array.array("d", [0.0]) * n
    inv_sr = 1.0 / SR
    sin = math.sin
    exp = math.exp
    w = TAU * freq

    # Micro fade-out tail to eliminate note-end clicks
    rel_n = min(n, max(64, int(0.025 * SR)))
    rel_start = n - rel_n

    if timbre == "rhodes":
        # 1980s Warm Rhodes electric piano: fundamental + bell tine + gentle tremolo
        w2 = w * 2.0
        w3 = w * 3.0
        w4 = w * 4.0
        w7 = w * 7.01
        att_inv = 1.0 / max(1, int(0.008 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            body = exp(-t * 1.45)
            tine = exp(-t * 11.0)
            trem = 0.94 + 0.06 * sin(TAU * 4.8 * t)
            v = (
                0.66 * sin(w * t) * body
                + 0.22 * sin(w2 * t) * exp(-t * 2.6)
                + 0.08 * sin(w3 * t) * exp(-t * 4.2)
                + 0.07 * sin(w4 * t) * tine
                + 0.04 * sin(w7 * t) * tine
            )
            out[i] = v * att * trem

    elif timbre == "retro_brass":
        # 1980s Warm analog brass: rich odd/even harmonics + soft brass swell + vibrato
        att_inv = 1.0 / max(1, int(0.055 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            swell = 0.72 + 0.28 * (1.0 - exp(-t * 6.5))
            vib = 0.0035 * sin(TAU * 5.2 * t) * min(1.0, t * 2.5)
            ph = w * (t + vib / freq)
            bright = 0.55 + 0.45 * exp(-t * 1.8)
            v = (
                0.56 * sin(ph)
                + 0.28 * sin(2.0 * ph) * bright
                + 0.14 * sin(3.0 * ph) * bright
                + 0.07 * sin(4.0 * ph) * bright * bright
                + 0.03 * sin(5.0 * ph) * bright * bright
            )
            out[i] = v * att * swell * exp(-t * 0.55)

    elif timbre == "fm_crystal":
        # 1990s Crisp DX7-style FM crystal keys: fast-decaying bright modulator
        att_inv = 1.0 / max(1, int(0.004 * SR))
        mod_w1 = w * 2.0
        mod_w2 = w * 3.5
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            idx1 = 1.65 * exp(-t * 9.5) + 0.22 * exp(-t * 1.6)
            idx2 = 0.75 * exp(-t * 16.0)
            v = (
                0.72 * sin(w * t + idx1 * sin(mod_w1 * t)) * exp(-t * 1.85)
                + 0.28 * sin(w * 2.0 * t + idx2 * sin(mod_w2 * t)) * exp(-t * 3.4)
            )
            out[i] = v * att

    elif timbre == "urban_synth":
        # 1990s City-pop glossy poly-lead synth with chorus detune
        att_inv = 1.0 / max(1, int(0.015 * SR))
        wd1 = w * 1.0032
        wd2 = w * 0.9968
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            flt = 0.45 + 0.55 * exp(-t * 3.2)
            v = (
                0.42 * (sin(wd1 * t) + sin(wd2 * t))
                + 0.24 * sin(2.0 * w * t) * flt
                + 0.11 * sin(3.0 * w * t) * flt
                + 0.05 * sin(4.0 * w * t) * flt * flt
            )
            out[i] = v * att * exp(-t * 0.95)

    elif timbre == "glass_guitar":
        # 2000s Transparent glass acoustic guitar pluck: crisp pick + woody harmonics
        att_inv = 1.0 / max(1, int(0.0025 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            v = (
                0.55 * sin(w * t) * exp(-t * 2.1)
                + 0.28 * sin(2.0 * w * t + 0.3) * exp(-t * 3.5)
                + 0.14 * sin(3.0 * w * t + 0.7) * exp(-t * 5.6)
                + 0.08 * sin(4.0 * w * t) * exp(-t * 8.5)
                + 0.05 * sin(5.0 * w * t) * exp(-t * 12.0)
                + 0.03 * sin(6.0 * w * t) * exp(-t * 16.0)
            )
            out[i] = v * att

    elif timbre == "bell_lead":
        # 2000s Singing clear crystalline lead with warm sustain
        att_inv = 1.0 / max(1, int(0.010 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            vib = 0.0025 * sin(TAU * 5.6 * t) * min(1.0, t * 3.0)
            ph = w * (t + vib / freq)
            v = (
                0.65 * sin(ph) * exp(-t * 1.15)
                + 0.22 * sin(2.0 * ph) * exp(-t * 2.4)
                + 0.09 * sin(3.0 * ph) * exp(-t * 4.8)
                + 0.05 * sin(4.01 * ph) * exp(-t * 9.5)
            )
            out[i] = v * att

    elif timbre == "cloud_pluck":
        # 2010s Modern mobile cloud marimba-synth pluck: crisp transient + warm bloom
        att_inv = 1.0 / max(1, int(0.003 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            snap = exp(-t * 18.0)
            v = (
                0.68 * sin(w * t) * exp(-t * 2.8)
                + 0.22 * sin(2.0 * w * t) * exp(-t * 5.8)
                + 0.10 * sin(3.0 * w * t) * exp(-t * 10.5)
                + 0.08 * sin(4.0 * w * t) * snap
            )
            out[i] = v * att

    elif timbre == "mobile_lead":
        # 2010s Modern warm glossy vocal-formant synth lead
        att_inv = 1.0 / max(1, int(0.018 * SR))
        wd1 = w * 1.0024
        wd2 = w * 0.9976
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            vib = 0.0022 * sin(TAU * 5.4 * t) * min(1.0, t * 2.0)
            ph1 = wd1 * (t + vib / freq)
            ph2 = wd2 * (t + vib / freq)
            v = (
                0.44 * (sin(ph1) + sin(ph2))
                + 0.20 * sin(2.0 * w * t) * exp(-t * 1.8)
                + 0.07 * sin(3.0 * w * t) * exp(-t * 3.0)
            )
            out[i] = v * att * exp(-t * 0.85)

    elif timbre == "compute_pulse":
        # 2020s Pulsing neural compute sequencer: resonant percussive synth arpeggio
        att_inv = 1.0 / max(1, int(0.004 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            res = exp(-t * 14.0)
            v = (
                0.56 * sin(w * t) * exp(-t * 4.2)
                + 0.26 * sin(2.0 * w * t) * exp(-t * 6.5)
                + 0.15 * sin(3.0 * w * t) * res
                + 0.10 * sin(5.0 * w * t) * res
            )
            out[i] = v * att

    elif timbre == "scifi_horn":
        # 2020s Noble cinematic symphonic horn + glass halo
        att_inv = 1.0 / max(1, int(0.085 * SR))
        wd1 = w * 1.0022
        wd2 = w * 0.9978
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            bloom = 0.65 + 0.35 * (1.0 - exp(-t * 3.0))
            v = (
                0.42 * (sin(wd1 * t) + sin(wd2 * t))
                + 0.24 * sin(2.0 * w * t) * bloom
                + 0.12 * sin(3.0 * w * t) * bloom * exp(-t * 0.8)
                + 0.06 * sin(4.0 * w * t) * exp(-t * 1.4)
            )
            out[i] = v * att * exp(-t * 0.40)

    elif timbre == "warm_pad":
        # Lush warm ensemble pad (slow attack, rich chorus harmonics)
        att_inv = 1.0 / max(1, int(min(0.45, dur_s * 0.32) * SR))
        wd1 = w * 1.0038
        wd2 = w * 0.9962
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            shimmer = 0.86 + 0.14 * sin(TAU * 0.65 * t)
            v = (
                0.42 * (sin(wd1 * t) + sin(wd2 * t))
                + 0.17 * sin(2.0 * wd1 * t + 0.4)
                + 0.07 * sin(3.0 * wd2 * t + 1.1)
            )
            out[i] = v * att * shimmer

    elif timbre == "string_pad":
        # 2000s / 2020s Bowed orchestral string ensemble pad
        att_inv = 1.0 / max(1, int(min(0.55, dur_s * 0.35) * SR))
        wd1 = w * 1.0045
        wd2 = w * 0.9955
        wd3 = w * 1.0018
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            vib = 0.0028 * sin(TAU * 4.9 * t) * min(1.0, t * 1.2)
            p1 = wd1 * (t + vib / freq)
            p2 = wd2 * (t - vib / freq)
            p3 = wd3 * t
            v = (
                0.34 * (sin(p1) + sin(p2))
                + 0.18 * sin(2.0 * p3)
                + 0.11 * sin(3.0 * p1)
                + 0.06 * sin(4.0 * p2)
                + 0.03 * sin(5.0 * p3)
            )
            out[i] = v * att

    elif timbre == "deep_sub_pad":
        # 2010s Deep diving warm low-pass synth pad with gentle pulse breathing
        att_inv = 1.0 / max(1, int(min(0.38, dur_s * 0.30) * SR))
        wd1 = w * 1.0030
        wd2 = w * 0.9970
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            breath = 0.82 + 0.18 * sin(TAU * 2.066 * t - 1.2)
            v = (
                0.48 * (sin(wd1 * t) + sin(wd2 * t))
                + 0.14 * sin(2.0 * w * t)
                + 0.05 * sin(0.5 * w * t)
            )
            out[i] = v * att * breath

    elif timbre == "bass_warm":
        # Warm analog/finger bass (clean sub + woody 2nd/3rd harmonics)
        att_inv = 1.0 / max(1, int(0.008 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            v = (
                0.72 * sin(w * t) * exp(-t * 1.4)
                + 0.24 * sin(2.0 * w * t) * exp(-t * 3.8)
                + 0.08 * sin(3.0 * w * t) * exp(-t * 7.5)
            )
            out[i] = v * att

    elif timbre == "bass_fm":
        # 1990s Bouncy FM synth bass
        att_inv = 1.0 / max(1, int(0.005 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            idx = 1.15 * exp(-t * 11.0) + 0.18 * exp(-t * 2.2)
            v = 0.78 * sin(w * t + idx * sin(2.0 * w * t)) * exp(-t * 2.1) + 0.22 * sin(w * t) * exp(-t * 1.5)
            out[i] = v * att

    elif timbre == "bass_sub":
        # 2010s / 2020s Deep modern sub bass
        att_inv = 1.0 / max(1, int(0.012 * SR))
        for i in range(n):
            t = i * inv_sr
            att = i * att_inv if i * att_inv < 1.0 else 1.0
            v = (
                0.80 * sin(w * t) * exp(-t * 1.05)
                + 0.18 * sin(2.0 * w * t) * exp(-t * 3.4)
                + 0.05 * sin(3.0 * w * t) * exp(-t * 8.0)
            )
            out[i] = v * att

    else:
        for i in range(n):
            t = i * inv_sr
            out[i] = sin(w * t) * exp(-t * 2.0)

    # Smooth cosine release fade at end of note
    if rel_n > 0:
        inv_rel = 1.0 / rel_n
        for j in range(rel_n):
            out[rel_start + j] *= 0.5 * (1.0 + math.cos(math.pi * j * inv_rel))
    return out


def _render_drum_hit(kind: str, style: str, rng: random.Random) -> array.array:
    """Synthesize tactile percussion hits at 44.1kHz."""
    sin = math.sin
    exp = math.exp
    inv_sr = 1.0 / SR

    if kind == "kick":
        dur = 0.24 if style != "scifi" else 0.34
        n = int(dur * SR)
        out = array.array("d", [0.0]) * n
        f_hi = {"vintage": 115.0, "urban": 135.0, "acoustic": 122.0, "cloud": 112.0, "scifi": 96.0}.get(style, 120.0)
        f_lo = {"vintage": 48.0, "urban": 50.0, "acoustic": 52.0, "cloud": 44.0, "scifi": 38.0}.get(style, 48.0)
        decay = 11.5 if style != "scifi" else 7.8
        phase = 0.0
        for i in range(n):
            t = i * inv_sr
            freq = f_lo + (f_hi - f_lo) * exp(-t * 38.0)
            phase += TAU * freq * inv_sr
            click = sin(TAU * 950.0 * t) * exp(-t * 160.0) * 0.18
            env = (min(1.0, t / 0.0025)) * exp(-t * decay)
            out[i] = (sin(phase) * 0.88 + click) * env
        return out

    if kind == "snare":
        dur = 0.20 if style != "urban" else 0.23
        n = int(dur * SR)
        out = array.array("d", [0.0]) * n
        tone_f = {"vintage": 185.0, "urban": 210.0, "acoustic": 195.0, "cloud": 225.0, "scifi": 165.0}.get(style, 195.0)
        lp = 0.0
        hp = 0.0
        prev = 0.0
        for i in range(n):
            t = i * inv_sr
            noise = rng.uniform(-1.0, 1.0)
            hp = 0.82 * (hp + noise - prev)
            prev = noise
            lp += 0.32 * (hp - lp)
            tone = sin(TAU * tone_f * (1.0 - 0.25 * min(1.0, t * 14.0)) * t) * exp(-t * 24.0)
            n_env = exp(-t * (16.0 if style == "urban" else 20.0))
            out[i] = (tone * 0.42 + lp * 0.58 * n_env) * min(1.0, t / 0.0015)
        return out

    if kind == "rim":
        n = int(0.065 * SR)
        out = array.array("d", [0.0]) * n
        for i in range(n):
            t = i * inv_sr
            v = (sin(TAU * 780.0 * t) * 0.55 + sin(TAU * 1640.0 * t) * 0.35 + rng.uniform(-0.15, 0.15)) * exp(-t * 72.0)
            out[i] = v * min(1.0, t / 0.0008)
        return out

    if kind == "hat":
        dur = 0.055 if style != "scifi" else 0.070
        n = int(dur * SR)
        out = array.array("d", [0.0]) * n
        hp = 0.0
        prev = 0.0
        for i in range(n):
            t = i * inv_sr
            x = rng.uniform(-1.0, 1.0)
            hp = 0.65 * (hp + x - prev)
            prev = x
            metal = (sin(TAU * 6240.0 * t) + sin(TAU * 8730.0 * t)) * 0.12
            out[i] = (hp * 0.72 + metal) * exp(-t * 68.0) * min(1.0, t / 0.001)
        return out

    if kind == "open_hat":
        n = int(0.18 * SR)
        out = array.array("d", [0.0]) * n
        hp = 0.0
        prev = 0.0
        for i in range(n):
            t = i * inv_sr
            x = rng.uniform(-1.0, 1.0)
            hp = 0.68 * (hp + x - prev)
            prev = x
            out[i] = hp * 0.65 * exp(-t * 17.0) * min(1.0, t / 0.002)
        return out

    if kind == "shaker":
        n = int(0.060 * SR)
        out = array.array("d", [0.0]) * n
        hp = 0.0
        prev = 0.0
        for i in range(n):
            t = i * inv_sr
            x = rng.uniform(-1.0, 1.0)
            hp = 0.60 * (hp + x - prev)
            prev = x
            env = min(1.0, t / 0.012) * exp(-t * 46.0)
            out[i] = hp * 0.45 * env
        return out

    return array.array("d", [0.0]) * 64


# ==============================================================================
# Fast Block-Vectorized Stereo Schroeder Reverb & Mastering
# ==============================================================================

def _comb_iir_block(x: list[float], delay: int, feedback: float, damp: float) -> list[float]:
    """Exact damped IIR comb filter processed in delay-sized blocks for speed."""
    n = len(x)
    y = [0.0] * n
    # First block has no feedback yet
    y[:delay] = x[:delay]
    g = feedback
    one_m_d = 1.0 - damp
    # Subtle 1-tap smoothing approximation across feedback bounce (3-tap zero-phase-ish damping)
    pos = delay
    while pos < n:
        end = pos + delay
        if end > n:
            end = n
        prev_start = pos - delay
        prev_slice = y[prev_start : prev_start + (end - pos)]
        cur_x = x[pos:end]
        if damp > 0.001 and len(prev_slice) > 1:
            # Blend adjacent feedback samples to damp harsh high-frequency ringing
            p0 = prev_slice[0]
            y[pos] = cur_x[0] + g * p0
            y[pos + 1 : end] = [
                cx + g * (one_m_d * p_cur + damp * p_prev)
                for cx, p_cur, p_prev in zip(cur_x[1:], prev_slice[1:], prev_slice[:-1])
            ]
        else:
            y[pos:end] = [cx + g * py for cx, py in zip(cur_x, prev_slice)]
        pos = end
    return y


def _allpass_block(x: list[float], delay: int, g: float) -> list[float]:
    """Exact Schroeder all-pass diffuser processed in delay-sized blocks."""
    n = len(x)
    v = [0.0] * n
    y = [0.0] * n
    v[:delay] = x[:delay]
    ng = -g
    y[:delay] = [ng * s for s in v[:delay]]
    pos = delay
    while pos < n:
        end = pos + delay
        if end > n:
            end = n
        prev_v = v[pos - delay : pos - delay + (end - pos)]
        cur_x = x[pos:end]
        cur_v = [cx + g * pv for cx, pv in zip(cur_x, prev_v)]
        v[pos:end] = cur_v
        y[pos:end] = [ng * cv + pv for cv, pv in zip(cur_v, prev_v)]
        pos = end
    return y


def apply_stereo_schroeder_reverb(
    left: list[float],
    right: list[float],
    wet: float = 0.22,
    decay_scale: float = 1.0,
) -> tuple[list[float], list[float]]:
    """
    Lightweight stereo Schroeder reverb (4 prime-delay damped combs + 2 all-pass
    diffusers per channel with L/R stereo decorrelation + gentle cross-feed).
    """
    n = len(left)
    # Cross-fed reverb send for natural stereo glue
    send_l = [0.75 * a + 0.25 * b for a, b in zip(left, right)]
    send_r = [0.25 * a + 0.75 * b for a, b in zip(left, right)]

    # Prime sample delays (~29ms, 37ms, 43ms, 53ms) with stereo spread offsets
    comb_l_specs = [(1307, 0.74), (1627, 0.71), (1901, 0.68), (2339, 0.65)]
    comb_r_specs = [(1361, 0.74), (1669, 0.71), (1951, 0.68), (2389, 0.65)]

    acc_l = [0.0] * n
    for d, fb in comb_l_specs:
        fb_eff = min(0.84, fb * decay_scale)
        c = _comb_iir_block(send_l, d, fb_eff, 0.28)
        acc_l = [a + b for a, b in zip(acc_l, c)]
    acc_l = [s * 0.25 for s in acc_l]
    acc_l = _allpass_block(acc_l, 227, 0.5)
    acc_l = _allpass_block(acc_l, 541, 0.45)

    acc_r = [0.0] * n
    for d, fb in comb_r_specs:
        fb_eff = min(0.84, fb * decay_scale)
        c = _comb_iir_block(send_r, d, fb_eff, 0.28)
        acc_r = [a + b for a, b in zip(acc_r, c)]
    acc_r = [s * 0.25 for s in acc_r]
    acc_r = _allpass_block(acc_r, 251, 0.5)
    acc_r = _allpass_block(acc_r, 577, 0.45)

    dry = 1.0 - wet * 0.35
    out_l = [dry * a + wet * b for a, b in zip(left, acc_l)]
    out_r = [dry * a + wet * b for a, b in zip(right, acc_r)]
    return out_l, out_r


def wrap_seamless_loop(
    left: list[float],
    right: list[float],
    loop_samples: int,
) -> tuple[list[float], list[float]]:
    """
    Wrap the post-loop reverb/sustain tail onto the beginning of the track so the
    loop seam is completely continuous with zero energy dip or click.
    """
    tail_len = len(left) - loop_samples
    out_l = left[:loop_samples]
    out_r = right[:loop_samples]
    if tail_len > 0:
        fade_len = min(tail_len, int(0.15 * SR))
        fade_start = tail_len - fade_len
        for i in range(tail_len):
            w = 1.0
            if i >= fade_start and fade_len > 0:
                w = 0.5 * (1.0 + math.cos(math.pi * (i - fade_start) / fade_len))
            out_l[i] += left[loop_samples + i] * w
            out_r[i] += right[loop_samples + i] * w

    # Micro boundary blend (4ms) to guarantee zero single-sample step across seam
    seam_n = min(192, loop_samples // 16)
    for i in range(seam_n):
        t = i / seam_n
        # Blend last few samples smoothly toward sample 0 value
        k = 1.0 - t
        idx_end = loop_samples - seam_n + i
        out_l[idx_end] = out_l[idx_end] * k + out_l[0] * (1.0 - k) * 0.15
        out_r[idx_end] = out_r[idx_end] * k + out_r[0] * (1.0 - k) * 0.15
    return out_l, out_r


def master_loudness(
    left: list[float],
    right: list[float],
    target_rms_db: float = TARGET_RMS_DB,
    knee_thresh: float = 0.76,
    ceiling: float = 0.89,
) -> tuple[list[float], list[float], float, float]:
    """Calibrate stereo RMS to ~-14.5 dB with soft-knee limiting (zero clipping)."""
    n = len(left)
    target_lin = 10.0 ** (target_rms_db / 20.0)

    def _rms(la: list[float], ra: list[float]) -> float:
        sq = sum(x * x for x in la) + sum(x * x for x in ra)
        return math.sqrt(sq / max(1, 2 * len(la)))

    cur_rms = _rms(left, right)
    if cur_rms <= 1e-9:
        return left, right, -120.0, 0.0

    gain = target_lin / cur_rms
    span = ceiling - knee_thresh
    tanh = math.tanh

    def _limit_chan(ch: list[float], g: float) -> list[float]:
        res = [0.0] * n
        for i, s in enumerate(ch):
            v = s * g
            av = abs(v)
            if av > knee_thresh:
                v = math.copysign(knee_thresh + span * tanh((av - knee_thresh) / span), v)
            res[i] = v
        return res

    ml = _limit_chan(left, gain)
    mr = _limit_chan(right, gain)

    # Fine-tune second pass if limiter shaved >0.15 dB of RMS
    rms2 = _rms(ml, mr)
    if rms2 > 1e-9:
        ratio = target_lin / rms2
        if abs(ratio - 1.0) > 0.015:
            ml = _limit_chan(ml, ratio)
            mr = _limit_chan(mr, ratio)
            rms2 = _rms(ml, mr)

    peak = max(max(abs(x) for x in ml), max(abs(x) for x in mr))
    rms_db = 20.0 * math.log10(max(1e-9, rms2))
    peak_db = 20.0 * math.log10(max(1e-9, peak))
    return ml, mr, rms_db, peak_db


# ==============================================================================
# Track Sequencer & Mixer
# ==============================================================================

class StereoTrackBuilder:
    def __init__(self, bpm: float, total_bars: int, drum_style: str, seed: int) -> None:
        self.bpm = bpm
        self.beat_s = 60.0 / bpm
        self.bar_s = self.beat_s * 4.0
        self.total_bars = total_bars
        self.loop_samples = int(round(total_bars * self.bar_s * SR))
        self.tail_samples = int(round(4.0 * SR))
        self.buf_len = self.loop_samples + self.tail_samples
        self.left: list[float] = [0.0] * self.buf_len
        self.right: list[float] = [0.0] * self.buf_len
        self._voice_cache: dict[tuple[str, int, int], array.array] = {}
        self._rng = random.Random(seed)
        self._drums: dict[str, array.array] = {
            k: _render_drum_hit(k, drum_style, self._rng)
            for k in ("kick", "snare", "rim", "hat", "open_hat", "shaker")
        }

    def _get_note(self, timbre: str, midi: int, dur_s: float) -> array.array:
        # Quantize duration to 10ms buckets so cache hit rate is >92%
        dur_q = max(5, int(round(dur_s * 100.0)))
        key = (timbre, midi, dur_q)
        buf = self._voice_cache.get(key)
        if buf is None:
            buf = _render_voice_mono(timbre, midi_to_hz(midi), dur_q * 0.01)
            self._voice_cache[key] = buf
        return buf

    def add_note(
        self,
        timbre: str,
        midi: int,
        start_beat: float,
        dur_beats: float,
        amp: float,
        pan: float = 0.0,
    ) -> None:
        if midi <= 0 or amp <= 0.0001:
            return
        start_i = int(round(start_beat * self.beat_s * SR))
        if start_i < 0 or start_i >= self.buf_len:
            return
        src = self._get_note(timbre, midi, dur_beats * self.beat_s)
        gl, gr = pan_gains(pan)
        gl *= amp
        gr *= amp
        end_i = min(self.buf_len, start_i + len(src))
        seg_len = end_i - start_i
        if seg_len <= 0:
            return
        s_slice = src[:seg_len]
        self.left[start_i:end_i] = [a + b * gl for a, b in zip(self.left[start_i:end_i], s_slice)]
        self.right[start_i:end_i] = [a + b * gr for a, b in zip(self.right[start_i:end_i], s_slice)]

    def add_chord_pad(
        self,
        timbre: str,
        chord_midis: list[int],
        start_beat: float,
        dur_beats: float,
        amp: float,
        spread: float = 0.52,
    ) -> None:
        if not chord_midis:
            return
        n = len(chord_midis)
        per_amp = amp / math.sqrt(n)
        for idx, m in enumerate(chord_midis):
            # Spread voices symmetrically across the stereo field
            frac = (idx / max(1, n - 1)) * 2.0 - 1.0 if n > 1 else 0.0
            self.add_note(timbre, m, start_beat, dur_beats, per_amp, pan=frac * spread)

    def add_drum(self, kind: str, start_beat: float, amp: float, pan: float = 0.0) -> None:
        src = self._drums.get(kind)
        if src is None or amp <= 0.0001:
            return
        start_i = int(round(start_beat * self.beat_s * SR))
        if start_i < 0 or start_i >= self.buf_len:
            return
        gl, gr = pan_gains(pan)
        gl *= amp
        gr *= amp
        end_i = min(self.buf_len, start_i + len(src))
        seg_len = end_i - start_i
        if seg_len <= 0:
            return
        s_slice = src[:seg_len]
        self.left[start_i:end_i] = [a + b * gl for a, b in zip(self.left[start_i:end_i], s_slice)]
        self.right[start_i:end_i] = [a + b * gr for a, b in zip(self.right[start_i:end_i], s_slice)]


# ==============================================================================
# Musical Arrangement Helper (6-Section Song Architecture)
# ==============================================================================

def _parse_chord(notes: list[str]) -> list[int]:
    return [note_name_to_midi(x) for x in notes]


def _schedule_melody_phrase(
    tb: StereoTrackBuilder,
    timbre: str,
    bar_start: int,
    phrase: list[tuple[float, str, float, float]],
    gain: float,
    pan: float,
    octave_shift: int = 0,
) -> None:
    """phrase item: (beat_offset_within_phrase, note_name, dur_beats, vel)."""
    base_beat = bar_start * 4.0
    for b_off, note_s, dur_b, vel in phrase:
        midi = note_name_to_midi(note_s) + 12 * octave_shift
        tb.add_note(timbre, midi, base_beat + b_off, dur_b, gain * vel, pan=pan)


def _schedule_drums_bar(
    tb: StereoTrackBuilder,
    bar_idx: int,
    pattern: str,
    intensity: float,
    is_fill: bool = False,
) -> None:
    """Schedule tasteful 16th-note groove for a single 4/4 bar."""
    b0 = bar_idx * 4.0
    if intensity <= 0.01:
        return
    if pattern == "soft_pulse":
        tb.add_drum("kick", b0 + 0.0, 0.24 * intensity, 0.0)
        tb.add_drum("shaker", b0 + 0.5, 0.08 * intensity, -0.35)
        tb.add_drum("rim", b0 + 2.0, 0.14 * intensity, 0.22)
        tb.add_drum("shaker", b0 + 2.5, 0.08 * intensity, 0.35)
        tb.add_drum("shaker", b0 + 3.5, 0.09 * intensity, -0.30)
    elif pattern == "vintage80s":
        tb.add_drum("kick", b0 + 0.0, 0.32 * intensity, 0.0)
        tb.add_drum("kick", b0 + 2.5, 0.25 * intensity, 0.0)
        tb.add_drum("snare", b0 + 1.0, 0.22 * intensity, 0.08)
        tb.add_drum("snare", b0 + 3.0, 0.24 * intensity, 0.08)
        for s in range(8):
            pan = -0.32 if s % 2 == 0 else 0.32
            vel = 0.13 if s % 2 == 0 else 0.08
            tb.add_drum("hat", b0 + s * 0.5, vel * intensity, pan)
    elif pattern == "citypop90s":
        tb.add_drum("kick", b0 + 0.0, 0.35 * intensity, 0.0)
        tb.add_drum("kick", b0 + 1.75, 0.20 * intensity, 0.0)
        tb.add_drum("kick", b0 + 2.5, 0.30 * intensity, 0.0)
        tb.add_drum("snare", b0 + 1.0, 0.26 * intensity, -0.06)
        tb.add_drum("snare", b0 + 3.0, 0.28 * intensity, -0.06)
        for s in range(16):
            if s in (2, 6, 10, 14):
                tb.add_drum("shaker", b0 + s * 0.25, 0.10 * intensity, 0.38 if s % 4 == 2 else -0.38)
            elif s % 2 == 0:
                tb.add_drum("hat", b0 + s * 0.25, (0.14 if s % 4 == 0 else 0.09) * intensity, -0.28 if s % 4 == 0 else 0.28)
        tb.add_drum("open_hat", b0 + 3.5, 0.11 * intensity, 0.30)
    elif pattern == "acoustic00s":
        tb.add_drum("kick", b0 + 0.0, 0.30 * intensity, 0.0)
        tb.add_drum("kick", b0 + 2.0, 0.22 * intensity, 0.0)
        tb.add_drum("kick", b0 + 2.75, 0.18 * intensity, 0.0)
        tb.add_drum("snare", b0 + 1.0, 0.22 * intensity, 0.10)
        tb.add_drum("snare", b0 + 3.0, 0.24 * intensity, 0.10)
        for s in range(8):
            tb.add_drum("shaker" if s % 2 == 1 else "hat", b0 + s * 0.5, 0.10 * intensity, -0.34 if s % 2 == 0 else 0.34)
    elif pattern == "cloud10s":
        tb.add_drum("kick", b0 + 0.0, 0.34 * intensity, 0.0)
        tb.add_drum("kick", b0 + 1.5, 0.22 * intensity, 0.0)
        tb.add_drum("kick", b0 + 2.0, 0.28 * intensity, 0.0)
        tb.add_drum("rim", b0 + 1.0, 0.20 * intensity, -0.18)
        tb.add_drum("snare", b0 + 3.0, 0.22 * intensity, 0.12)
        for s in range(16):
            if s % 2 == 0:
                tb.add_drum("hat", b0 + s * 0.25, (0.11 if s % 4 == 0 else 0.07) * intensity, 0.32 if s % 4 == 0 else -0.32)
            elif s in (7, 15):
                tb.add_drum("hat", b0 + s * 0.25, 0.06 * intensity, 0.42)
    elif pattern == "scifi20s":
        tb.add_drum("kick", b0 + 0.0, 0.33 * intensity, 0.0)
        tb.add_drum("kick", b0 + 2.5, 0.24 * intensity, 0.0)
        tb.add_drum("rim", b0 + 1.0, 0.14 * intensity, -0.26)
        tb.add_drum("snare", b0 + 2.0, 0.19 * intensity, 0.14)
        tb.add_drum("rim", b0 + 3.5, 0.13 * intensity, 0.26)
        for s in range(8):
            tb.add_drum("hat", b0 + s * 0.5, (0.09 if s % 2 == 0 else 0.06) * intensity, -0.40 if s % 2 == 0 else 0.40)

    if is_fill:
        tb.add_drum("rim", b0 + 3.0, 0.16 * intensity, -0.20)
        tb.add_drum("snare", b0 + 3.25, 0.18 * intensity, 0.10)
        tb.add_drum("snare", b0 + 3.5, 0.22 * intensity, -0.05)
        tb.add_drum("open_hat", b0 + 3.75, 0.14 * intensity, 0.30)


def _schedule_bar_arp(
    tb: StereoTrackBuilder,
    timbre: str,
    bar_idx: int,
    chord: list[int],
    mode: str,
    amp: float,
) -> None:
    """Broken-chord stereo arpeggiation with distinct era rhythms."""
    if not chord or amp <= 0.0001:
        return
    b0 = bar_idx * 4.0
    n = len(chord)
    if mode == "8th_updown":
        order = [0, 1, 2, n - 1, 2, 1, 2, n - 1]
        for s, ci in enumerate(order):
            m = chord[ci % n] + (12 if s in (3, 7) and n <= 3 else 0)
            pan = -0.45 + 0.90 * ((s % 4) / 3.0)
            tb.add_note(timbre, m, b0 + s * 0.5, 0.65, amp * (1.0 if s % 2 == 0 else 0.78), pan=pan)
    elif mode == "16th_guitar":
        # Acoustic guitar fingerpicking pattern (Travis/arpeggio)
        steps = [0, 2, 1, 3, 2, 3, 1, 2, 0, 2, 3, 2, 1, 3, 2, 1]
        for s, ci in enumerate(steps):
            if s in (4, 12):
                continue  # breathing space
            m = chord[ci % n]
            pan = -0.48 if s % 2 == 0 else 0.48
            vel = 1.0 if s in (0, 8) else (0.82 if s % 2 == 0 else 0.64)
            tb.add_note(timbre, m, b0 + s * 0.25, 0.55, amp * vel, pan=pan)
    elif mode == "16th_cloud":
        # Dotted-8th mobile cloud pluck sparkle
        hits = [0.0, 0.75, 1.5, 2.0, 2.75, 3.5]
        for k, off in enumerate(hits):
            m = chord[k % n] + (12 if k in (2, 5) else 0)
            pan = -0.52 if k % 2 == 0 else 0.52
            tb.add_note(timbre, m, b0 + off, 0.45, amp * (0.95 if k % 3 == 0 else 0.75), pan=pan)
    elif mode == "16th_pulse":
        # 2020s Pulsing neural compute 16th sequencer with stereo sweep
        order = [0, 1, 2, 1, 3, 2, 1, 2, 0, 2, 3, 2, 1, 3, 2, 0]
        for s, ci in enumerate(order):
            m = chord[ci % n]
            pan = math.sin((bar_idx * 16 + s) * 0.24) * 0.58
            accent = 1.0 if s % 4 == 0 else (0.78 if s % 2 == 0 else 0.56)
            tb.add_note(timbre, m, b0 + s * 0.25, 0.24, amp * accent, pan=pan)


def _schedule_bass_bar(
    tb: StereoTrackBuilder,
    timbre: str,
    bar_idx: int,
    root_midi: int,
    next_root_midi: int,
    style: str,
    amp: float,
) -> None:
    if amp <= 0.0001:
        return
    b0 = bar_idx * 4.0
    fifth = root_midi + 7
    oct_up = root_midi + 12
    passing = next_root_midi - 1 if next_root_midi > root_midi else next_root_midi + 2
    if style == "walking_warm":
        tb.add_note(timbre, root_midi, b0 + 0.0, 1.4, amp, 0.0)
        tb.add_note(timbre, fifth, b0 + 1.5, 0.9, amp * 0.85, 0.0)
        tb.add_note(timbre, root_midi, b0 + 2.5, 0.9, amp * 0.90, 0.0)
        tb.add_note(timbre, passing, b0 + 3.5, 0.48, amp * 0.78, 0.0)
    elif style == "citypop_bounce":
        tb.add_note(timbre, root_midi, b0 + 0.0, 0.70, amp, 0.0)
        tb.add_note(timbre, oct_up, b0 + 0.75, 0.45, amp * 0.78, 0.0)
        tb.add_note(timbre, root_midi, b0 + 1.5, 0.45, amp * 0.85, 0.0)
        tb.add_note(timbre, fifth, b0 + 2.0, 0.70, amp * 0.88, 0.0)
        tb.add_note(timbre, oct_up, b0 + 2.75, 0.45, amp * 0.75, 0.0)
        tb.add_note(timbre, passing, b0 + 3.5, 0.48, amp * 0.80, 0.0)
    elif style == "clean_drive":
        tb.add_note(timbre, root_midi, b0 + 0.0, 1.45, amp, 0.0)
        tb.add_note(timbre, root_midi, b0 + 1.5, 0.50, amp * 0.76, 0.0)
        tb.add_note(timbre, fifth, b0 + 2.0, 1.20, amp * 0.86, 0.0)
        tb.add_note(timbre, passing, b0 + 3.5, 0.48, amp * 0.74, 0.0)
    elif style == "sub_pulse":
        tb.add_note(timbre, root_midi, b0 + 0.0, 1.85, amp, 0.0)
        tb.add_note(timbre, root_midi, b0 + 2.0, 1.40, amp * 0.90, 0.0)
        tb.add_note(timbre, fifth, b0 + 3.5, 0.48, amp * 0.72, 0.0)


# ==============================================================================
# Five Era Compositions (Each 6 Sections: Intro -> A -> B -> Bridge -> A' -> Coda)
# ==============================================================================

def compose_1980s() -> tuple[StereoTrackBuilder, float, float]:
    """
    1980s: C Major / A Pentatonic, 116 BPM, 56 bars (~115.86s)
    Warm Rhodes electric piano + retro analog brass pentatonic warmth.
    Sections: Intro(8) -> A(12) -> B(10) -> Bridge(10) -> A'(10) -> Coda(6)
    """
    tb = StereoTrackBuilder(bpm=116.0, total_bars=56, drum_style="vintage", seed=198405)

    prog_intro = [
        (["C4", "E4", "G4", "B4"], "C2"), (["A3", "C4", "E4", "G4"], "A1"),
        (["F3", "A3", "C4", "E4"], "F2"), (["G3", "B3", "D4", "E4"], "G2"),
    ]
    prog_a = [
        (["C4", "E4", "G4", "B4"], "C2"), (["A3", "C4", "E4", "G4"], "A1"),
        (["F3", "A3", "C4", "E4"], "F2"), (["G3", "B3", "D4", "F4"], "G2"),
        (["E3", "G3", "B3", "D4"], "E2"), (["A3", "C4", "E4", "G4"], "A1"),
        (["D3", "F3", "A3", "C4"], "D2"), (["G3", "B3", "D4", "E4"], "G2"),
    ]
    prog_b = [
        (["F3", "A3", "C4", "E4"], "F2"), (["G3", "B3", "D4", "E4"], "G2"),
        (["E3", "G3", "B3", "D4"], "E2"), (["A3", "C4", "E4", "G4"], "A1"),
        (["D3", "F3", "A3", "C4"], "D2"), (["G3", "B3", "D4", "F4"], "G2"),
        (["C4", "E4", "G4", "B4"], "C2"), (["C4", "E4", "G4", "A4"], "C2"),
    ]
    prog_bridge = [
        (["A3", "C4", "E4", "G4"], "A1"), (["F3", "A3", "C4", "E4"], "F2"),
        (["C4", "E4", "G4", "B4"], "C2"), (["G3", "B3", "D4", "E4"], "G2"),
        (["D3", "F3", "A3", "C4"], "D2"), (["E3", "G3", "B3", "D4"], "E2"),
        (["F3", "A3", "C4", "E4"], "F2"), (["G3", "B3", "D4", "A4"], "G2"),
    ]

    # 4-bar memorable pentatonic main themes & counter-melodies
    mel_a1 = [
        (0.0, "E5", 1.0, 0.95), (1.0, "G5", 0.75, 1.0), (1.75, "A5", 0.75, 0.92), (2.5, "G5", 1.25, 0.88),
        (4.0, "E5", 0.75, 0.90), (4.75, "D5", 0.75, 0.85), (5.5, "C5", 1.5, 0.95), (7.0, "D5", 0.8, 0.82),
        (8.0, "E5", 1.0, 0.92), (9.0, "A5", 1.0, 1.0), (10.0, "G5", 0.75, 0.90), (10.75, "E5", 1.0, 0.88),
        (12.0, "D5", 1.5, 0.92), (13.5, "E5", 0.5, 0.84), (14.0, "G5", 1.8, 0.95),
    ]
    mel_a2 = [
        (0.0, "G5", 1.0, 0.95), (1.0, "A5", 0.75, 1.0), (1.75, "C6", 1.25, 1.0), (3.0, "A5", 0.85, 0.90),
        (4.0, "G5", 1.0, 0.92), (5.0, "E5", 0.75, 0.88), (5.75, "D5", 1.75, 0.90),
        (8.0, "C5", 0.75, 0.88), (8.75, "D5", 0.75, 0.90), (9.5, "E5", 1.0, 0.95), (10.5, "G5", 1.25, 0.96),
        (12.0, "A5", 1.0, 0.95), (13.0, "G5", 1.0, 0.90), (14.0, "E5", 1.8, 0.92),
    ]
    mel_b = [
        (0.0, "A5", 1.25, 1.0), (1.25, "G5", 0.75, 0.92), (2.0, "A5", 1.0, 0.96), (3.0, "C6", 0.9, 1.0),
        (4.0, "D6", 1.5, 1.0), (5.5, "C6", 0.5, 0.88), (6.0, "A5", 1.75, 0.92),
        (8.0, "G5", 1.0, 0.94), (9.0, "A5", 0.75, 0.96), (9.75, "C6", 1.25, 1.0), (11.0, "G5", 0.85, 0.90),
        (12.0, "E5", 1.25, 0.92), (13.25, "G5", 0.75, 0.94), (14.0, "A5", 1.85, 0.96),
    ]
    solo_bridge = [
        (0.0, "C5", 1.5, 0.92), (1.5, "D5", 0.5, 0.86), (2.0, "E5", 1.75, 0.98),
        (4.0, "G5", 1.0, 0.96), (5.0, "A5", 1.0, 1.0), (6.0, "G5", 1.75, 0.92),
        (8.0, "E5", 1.0, 0.94), (9.0, "G5", 0.75, 0.95), (9.75, "A5", 1.0, 0.98), (10.75, "C6", 1.1, 1.0),
        (12.0, "D6", 1.25, 1.0), (13.25, "C6", 0.75, 0.92), (14.0, "G5", 1.85, 0.94),
    ]
    counter_b = [
        (0.5, "C5", 1.5, 0.75), (2.5, "E5", 1.2, 0.78),
        (4.5, "G5", 1.5, 0.80), (6.5, "E5", 1.2, 0.74),
        (8.5, "D5", 1.5, 0.76), (10.5, "E5", 1.2, 0.78),
        (12.5, "C5", 1.5, 0.76), (14.5, "D5", 1.2, 0.74),
    ]

    sections = [
        ("intro", 0, 8, prog_intro),
        ("A", 8, 12, prog_a),
        ("B", 20, 10, prog_b),
        ("bridge", 30, 10, prog_bridge),
        ("A2", 40, 10, prog_a),
        ("coda", 50, 6, prog_intro),
    ]

    for sec_name, start_b, length_b, prog in sections:
        for i in range(length_b):
            bar = start_b + i
            ch_names, root_s = prog[i % len(prog)]
            _, next_root_s = prog[(i + 1) % len(prog)]
            ch = _parse_chord(ch_names)
            root_m = note_name_to_midi(root_s)
            next_m = note_name_to_midi(next_root_s)

            # Warm pad across all sections
            pad_amp = {"intro": 0.17, "A": 0.19, "B": 0.22, "bridge": 0.21, "A2": 0.23, "coda": 0.16}[sec_name]
            tb.add_chord_pad("warm_pad", ch, bar * 4.0, 4.15, pad_amp, spread=0.58)

            # Rhodes arpeggio & accompaniment
            arp_amp = {"intro": 0.17, "A": 0.16, "B": 0.18, "bridge": 0.14, "A2": 0.19, "coda": 0.14}[sec_name]
            _schedule_bar_arp(tb, "rhodes", bar, ch, "8th_updown", arp_amp)

            # Bassline enters after bar 2 of intro, eases in coda
            if not (sec_name == "intro" and i < 2):
                b_amp = 0.25 if sec_name in ("A", "B", "A2") else (0.19 if sec_name == "bridge" else 0.16)
                _schedule_bass_bar(tb, "bass_warm", bar, root_m, next_m, "walking_warm", b_amp)

            # Drums
            is_fill = (i == length_b - 1 and sec_name in ("intro", "A", "B", "bridge"))
            if sec_name == "intro":
                _schedule_drums_bar(tb, bar, "soft_pulse", 0.45 + 0.08 * i, is_fill=is_fill)
            elif sec_name == "coda":
                _schedule_drums_bar(tb, bar, "soft_pulse", max(0.15, 0.65 - 0.10 * i), is_fill=False)
            elif sec_name == "bridge":
                _schedule_drums_bar(tb, bar, "soft_pulse" if i < 4 else "vintage80s", 0.72, is_fill=is_fill)
            else:
                _schedule_drums_bar(tb, bar, "vintage80s", 0.95 if sec_name in ("B", "A2") else 0.82, is_fill=is_fill)

        # Section-specific lead & counter-melody phrasing
        if sec_name == "intro":
            _schedule_melody_phrase(tb, "rhodes", start_b + 4, mel_a1[:8], 0.22, -0.15)
        elif sec_name == "A":
            _schedule_melody_phrase(tb, "rhodes", start_b, mel_a1, 0.30, -0.14)
            _schedule_melody_phrase(tb, "rhodes", start_b + 4, mel_a2, 0.31, -0.14)
            _schedule_melody_phrase(tb, "retro_brass", start_b + 8, mel_a1, 0.24, 0.18)
        elif sec_name == "B":
            _schedule_melody_phrase(tb, "retro_brass", start_b, mel_b, 0.28, -0.12)
            _schedule_melody_phrase(tb, "rhodes", start_b, counter_b, 0.22, 0.34)
            _schedule_melody_phrase(tb, "retro_brass", start_b + 4, mel_a2, 0.27, -0.10)
            _schedule_melody_phrase(tb, "rhodes", start_b + 4, counter_b, 0.22, 0.34)
            _schedule_melody_phrase(tb, "rhodes", start_b + 8, mel_a1[:7], 0.25, -0.14)
        elif sec_name == "bridge":
            _schedule_melody_phrase(tb, "retro_brass", start_b, solo_bridge, 0.30, 0.06)
            _schedule_melody_phrase(tb, "retro_brass", start_b + 4, mel_b, 0.29, -0.08)
            _schedule_melody_phrase(tb, "rhodes", start_b + 4, counter_b, 0.20, 0.36)
            _schedule_melody_phrase(tb, "rhodes", start_b + 8, mel_a2[:7], 0.24, -0.12)
        elif sec_name == "A2":
            _schedule_melody_phrase(tb, "rhodes", start_b, mel_a1, 0.30, -0.18)
            _schedule_melody_phrase(tb, "retro_brass", start_b, mel_a1, 0.19, 0.20)
            _schedule_melody_phrase(tb, "rhodes", start_b + 4, mel_a2, 0.31, -0.16)
            _schedule_melody_phrase(tb, "retro_brass", start_b + 4, counter_b, 0.22, 0.32)
            _schedule_melody_phrase(tb, "rhodes", start_b + 8, mel_a1[:7], 0.26, -0.12)
        elif sec_name == "coda":
            _schedule_melody_phrase(tb, "rhodes", start_b, mel_a2[:8], 0.22, -0.10)
            tb.add_note("rhodes", note_name_to_midi("E5"), (start_b + 4) * 4.0, 3.0, 0.20, -0.12)
            tb.add_note("rhodes", note_name_to_midi("C5"), (start_b + 5) * 4.0, 3.6, 0.22, 0.0)

    return tb, 0.23, 0.98


def compose_1990s() -> tuple[StereoTrackBuilder, float, float]:
    """
    1990s: G Major, 126 BPM, 64 bars (~121.90s)
    Crisp FM crystal keys + urban city-pop synthesizer.
    Sections: Intro(8) -> A(12) -> B(12) -> Bridge(12) -> A'(12) -> Coda(8)
    """
    tb = StereoTrackBuilder(bpm=126.0, total_bars=64, drum_style="urban", seed=199308)

    prog_intro = [
        (["G3", "B3", "D4", "F#4"], "G2"), (["E3", "G3", "B3", "D4"], "E2"),
        (["C4", "E4", "G4", "B4"], "C2"), (["D3", "F#3", "A3", "C4"], "D2"),
    ]
    prog_a = [
        (["G3", "B3", "D4", "F#4"], "G2"), (["B3", "D4", "F#4", "A4"], "B1"),
        (["E3", "G3", "B3", "D4"], "E2"), (["D3", "F#3", "A3", "C4"], "D2"),
        (["C4", "E4", "G4", "B4"], "C2"), (["G3", "B3", "D4", "F#4"], "G2"),
        (["A3", "C4", "E4", "G4"], "A1"), (["D3", "F#3", "A3", "C4"], "D2"),
    ]
    prog_b = [
        (["C4", "E4", "G4", "B4"], "C2"), (["D3", "F#3", "A3", "C4"], "D2"),
        (["B3", "D4", "F#4", "A4"], "B1"), (["E3", "G3", "B3", "D4"], "E2"),
        (["A3", "C4", "E4", "G4"], "A1"), (["D3", "F#3", "A3", "C4"], "D2"),
        (["G3", "B3", "D4", "F#4"], "G2"), (["G3", "B3", "D4", "E4"], "G2"),
    ]
    prog_bridge = [
        (["E3", "G3", "B3", "D4"], "E2"), (["C4", "E4", "G4", "B4"], "C2"),
        (["G3", "B3", "D4", "F#4"], "G2"), (["D3", "F#3", "A3", "C4"], "D2"),
        (["F3", "A3", "C4", "E4"], "F2"), (["C4", "E4", "G4", "B4"], "C2"),
        (["A3", "C4", "E4", "G4"], "A1"), (["D3", "G3", "A3", "C4"], "D2"),
    ]

    mel_a1 = [
        (0.0, "B4", 0.75, 0.92), (0.75, "D5", 0.75, 0.96), (1.5, "G5", 1.0, 1.0), (2.5, "F#5", 0.75, 0.90), (3.25, "D5", 0.7, 0.86),
        (4.0, "E5", 1.0, 0.94), (5.0, "D5", 0.75, 0.88), (5.75, "B4", 1.5, 0.90),
        (8.0, "A4", 0.75, 0.88), (8.75, "B4", 0.75, 0.92), (9.5, "D5", 1.0, 0.96), (10.5, "E5", 1.25, 0.98),
        (12.0, "F#5", 1.0, 0.96), (13.0, "E5", 0.75, 0.90), (13.75, "D5", 1.8, 0.94),
    ]
    mel_a2 = [
        (0.0, "D5", 0.75, 0.95), (0.75, "G5", 0.75, 1.0), (1.5, "A5", 1.0, 1.0), (2.5, "B5", 1.25, 1.0),
        (4.0, "A5", 0.75, 0.94), (4.75, "G5", 0.75, 0.92), (5.5, "F#5", 1.5, 0.92),
        (8.0, "E5", 0.75, 0.92), (8.75, "F#5", 0.75, 0.95), (9.5, "G5", 1.0, 0.98), (10.5, "D5", 1.25, 0.92),
        (12.0, "E5", 1.0, 0.94), (13.0, "F#5", 0.75, 0.95), (13.75, "G5", 1.9, 1.0),
    ]
    mel_b = [
        (0.0, "G5", 1.0, 1.0), (1.0, "A5", 0.75, 0.96), (1.75, "B5", 1.25, 1.0), (3.0, "A5", 0.85, 0.92),
        (4.0, "F#5", 1.0, 0.95), (5.0, "G5", 0.75, 0.96), (5.75, "A5", 1.75, 0.98),
        (8.0, "E5", 1.0, 0.94), (9.0, "G5", 0.75, 0.96), (9.75, "F#5", 1.0, 0.94), (10.75, "D5", 1.0, 0.90),
        (12.0, "E5", 0.75, 0.92), (12.75, "F#5", 0.75, 0.95), (13.5, "G5", 2.1, 1.0),
    ]
    solo_bridge = [
        (0.0, "B5", 1.25, 0.98), (1.25, "A5", 0.75, 0.92), (2.0, "G5", 1.0, 0.95), (3.0, "E5", 0.85, 0.90),
        (4.0, "D5", 1.0, 0.94), (5.0, "E5", 0.75, 0.96), (5.75, "G5", 1.75, 0.98),
        (8.0, "A5", 1.0, 0.96), (9.0, "G5", 0.75, 0.92), (9.75, "F5", 1.0, 0.95), (10.75, "E5", 1.0, 0.92),
        (12.0, "D5", 1.0, 0.94), (13.0, "E5", 0.75, 0.96), (13.75, "F#5", 1.85, 0.98),
    ]
    counter_90s = [
        (0.5, "D5", 1.0, 0.76), (2.0, "B4", 1.25, 0.74),
        (4.5, "C5", 1.0, 0.78), (6.0, "D5", 1.25, 0.76),
        (8.5, "E5", 1.0, 0.80), (10.0, "D5", 1.25, 0.76),
        (12.5, "B4", 1.0, 0.76), (14.0, "D5", 1.4, 0.78),
    ]

    sections = [
        ("intro", 0, 8, prog_intro),
        ("A", 8, 12, prog_a),
        ("B", 20, 12, prog_b),
        ("bridge", 32, 12, prog_bridge),
        ("A2", 44, 12, prog_a),
        ("coda", 56, 8, prog_intro),
    ]

    for sec_name, start_b, length_b, prog in sections:
        for i in range(length_b):
            bar = start_b + i
            ch_names, root_s = prog[i % len(prog)]
            _, next_root_s = prog[(i + 1) % len(prog)]
            ch = _parse_chord(ch_names)
            root_m = note_name_to_midi(root_s)
            next_m = note_name_to_midi(next_root_s)

            pad_amp = {"intro": 0.16, "A": 0.18, "B": 0.21, "bridge": 0.20, "A2": 0.22, "coda": 0.15}[sec_name]
            tb.add_chord_pad("warm_pad", ch, bar * 4.0, 4.10, pad_amp, spread=0.56)

            arp_amp = {"intro": 0.18, "A": 0.16, "B": 0.18, "bridge": 0.15, "A2": 0.19, "coda": 0.14}[sec_name]
            _schedule_bar_arp(tb, "fm_crystal", bar, ch, "8th_updown", arp_amp)

            if not (sec_name == "intro" and i < 2):
                b_amp = 0.26 if sec_name in ("A", "B", "A2") else 0.20
                _schedule_bass_bar(tb, "bass_fm", bar, root_m, next_m, "citypop_bounce", b_amp)

            is_fill = (i == length_b - 1 and sec_name in ("intro", "A", "B", "bridge"))
            if sec_name == "intro":
                _schedule_drums_bar(tb, bar, "soft_pulse" if i < 4 else "citypop90s", 0.55 + 0.06 * i, is_fill=is_fill)
            elif sec_name == "coda":
                _schedule_drums_bar(tb, bar, "soft_pulse", max(0.15, 0.70 - 0.08 * i), is_fill=False)
            elif sec_name == "bridge":
                _schedule_drums_bar(tb, bar, "soft_pulse" if i < 4 else "citypop90s", 0.76, is_fill=is_fill)
            else:
                _schedule_drums_bar(tb, bar, "citypop90s", 0.96 if sec_name in ("B", "A2") else 0.86, is_fill=is_fill)

        if sec_name == "intro":
            _schedule_melody_phrase(tb, "fm_crystal", start_b + 4, mel_a1[:8], 0.23, -0.18)
        elif sec_name == "A":
            _schedule_melody_phrase(tb, "fm_crystal", start_b, mel_a1, 0.29, -0.15)
            _schedule_melody_phrase(tb, "fm_crystal", start_b + 4, mel_a2, 0.30, -0.15)
            _schedule_melody_phrase(tb, "urban_synth", start_b + 8, mel_a1, 0.26, 0.14)
        elif sec_name == "B":
            _schedule_melody_phrase(tb, "urban_synth", start_b, mel_b, 0.29, -0.12)
            _schedule_melody_phrase(tb, "fm_crystal", start_b, counter_90s, 0.21, 0.36)
            _schedule_melody_phrase(tb, "urban_synth", start_b + 4, mel_a2, 0.28, -0.12)
            _schedule_melody_phrase(tb, "fm_crystal", start_b + 4, counter_90s, 0.21, 0.36)
            _schedule_melody_phrase(tb, "urban_synth", start_b + 8, mel_b, 0.29, -0.10)
        elif sec_name == "bridge":
            _schedule_melody_phrase(tb, "urban_synth", start_b, solo_bridge, 0.30, 0.08)
            _schedule_melody_phrase(tb, "fm_crystal", start_b + 4, mel_b, 0.28, -0.16)
            _schedule_melody_phrase(tb, "urban_synth", start_b + 4, counter_90s, 0.21, 0.34)
            _schedule_melody_phrase(tb, "urban_synth", start_b + 8, solo_bridge, 0.28, 0.04)
        elif sec_name == "A2":
            _schedule_melody_phrase(tb, "fm_crystal", start_b, mel_a1, 0.28, -0.20)
            _schedule_melody_phrase(tb, "urban_synth", start_b, mel_a1, 0.20, 0.18)
            _schedule_melody_phrase(tb, "fm_crystal", start_b + 4, mel_a2, 0.29, -0.18)
            _schedule_melody_phrase(tb, "urban_synth", start_b + 4, counter_90s, 0.22, 0.34)
            _schedule_melody_phrase(tb, "urban_synth", start_b + 8, mel_a2, 0.28, 0.0)
        elif sec_name == "coda":
            _schedule_melody_phrase(tb, "fm_crystal", start_b, mel_a1[:8], 0.23, -0.14)
            _schedule_melody_phrase(tb, "fm_crystal", start_b + 4, mel_a2[:6], 0.20, 0.10)
            tb.add_note("fm_crystal", note_name_to_midi("G5"), (start_b + 6) * 4.0, 5.5, 0.22, 0.0)

    return tb, 0.21, 0.96


def compose_2000s() -> tuple[StereoTrackBuilder, float, float]:
    """
    2000s: D Major, 122 BPM, 60 bars (~118.03s)
    Transparent glass acoustic guitar arpeggio + lush orchestral string pad.
    Sections: Intro(8) -> A(12) -> B(10) -> Bridge(10) -> A'(12) -> Coda(8)
    """
    tb = StereoTrackBuilder(bpm=122.0, total_bars=60, drum_style="acoustic", seed=200311)

    prog_intro = [
        (["D4", "F#4", "A4", "C#5"], "D2"), (["A3", "C#4", "E4", "A4"], "A1"),
        (["B3", "D4", "F#4", "A4"], "B1"), (["G3", "B3", "D4", "F#4"], "G2"),
    ]
    prog_a = [
        (["D4", "F#4", "A4", "C#5"], "D2"), (["A3", "C#4", "E4", "A4"], "A1"),
        (["B3", "D4", "F#4", "A4"], "B1"), (["F#3", "A3", "C#4", "E4"], "F#2"),
        (["G3", "B3", "D4", "F#4"], "G2"), (["D4", "F#4", "A4", "C#5"], "D2"),
        (["E3", "G3", "B3", "D4"], "E2"), (["A3", "C#4", "E4", "G4"], "A1"),
    ]
    prog_b = [
        (["G3", "B3", "D4", "F#4"], "G2"), (["A3", "C#4", "E4", "A4"], "A1"),
        (["F#3", "A3", "C#4", "E4"], "F#2"), (["B3", "D4", "F#4", "A4"], "B1"),
        (["E3", "G3", "B3", "D4"], "E2"), (["A3", "C#4", "E4", "G4"], "A1"),
        (["D4", "F#4", "A4", "C#5"], "D2"), (["D4", "F#4", "A4", "B4"], "D2"),
    ]
    prog_bridge = [
        (["B3", "D4", "F#4", "A4"], "B1"), (["G3", "B3", "D4", "F#4"], "G2"),
        (["D4", "F#4", "A4", "C#5"], "D2"), (["A3", "C#4", "E4", "A4"], "A1"),
        (["E3", "G3", "B3", "D4"], "E2"), (["F#3", "A3", "C#4", "E4"], "F#2"),
        (["G3", "B3", "D4", "F#4"], "G2"), (["A3", "D4", "E4", "G4"], "A1"),
    ]

    mel_a1 = [
        (0.0, "F#5", 1.0, 0.94), (1.0, "A5", 0.75, 0.98), (1.75, "B5", 0.75, 0.95), (2.5, "A5", 1.25, 0.90),
        (4.0, "F#5", 0.75, 0.92), (4.75, "E5", 0.75, 0.88), (5.5, "D5", 1.5, 0.94), (7.0, "E5", 0.8, 0.84),
        (8.0, "F#5", 1.0, 0.95), (9.0, "D5", 0.75, 0.88), (9.75, "B4", 1.0, 0.90), (10.75, "D5", 1.0, 0.92),
        (12.0, "E5", 1.5, 0.95), (13.5, "F#5", 0.5, 0.88), (14.0, "A5", 1.85, 0.96),
    ]
    mel_a2 = [
        (0.0, "A5", 1.0, 0.96), (1.0, "B5", 0.75, 1.0), (1.75, "D6", 1.25, 1.0), (3.0, "C#6", 0.85, 0.94),
        (4.0, "B5", 1.0, 0.95), (5.0, "A5", 0.75, 0.92), (5.75, "F#5", 1.75, 0.94),
        (8.0, "G5", 0.75, 0.92), (8.75, "F#5", 0.75, 0.90), (9.5, "E5", 1.0, 0.94), (10.5, "F#5", 1.25, 0.95),
        (12.0, "E5", 1.0, 0.92), (13.0, "D5", 0.75, 0.90), (13.75, "D5", 1.9, 0.95),
    ]
    mel_b = [
        (0.0, "B5", 1.25, 1.0), (1.25, "A5", 0.75, 0.94), (2.0, "F#5", 1.0, 0.96), (3.0, "A5", 0.85, 0.95),
        (4.0, "C#6", 1.25, 1.0), (5.25, "B5", 0.75, 0.94), (6.0, "A5", 1.75, 0.96),
        (8.0, "G5", 1.0, 0.94), (9.0, "A5", 0.75, 0.96), (9.75, "B5", 1.25, 0.98), (11.0, "A5", 0.85, 0.92),
        (12.0, "F#5", 1.0, 0.94), (13.0, "E5", 0.75, 0.92), (13.75, "D5", 1.9, 0.96),
    ]
    solo_bridge = [
        (0.0, "D5", 1.25, 0.92), (1.25, "E5", 0.75, 0.90), (2.0, "F#5", 1.75, 0.98),
        (4.0, "G5", 1.0, 0.96), (5.0, "A5", 1.0, 1.0), (6.0, "B5", 1.75, 0.96),
        (8.0, "A5", 1.0, 0.95), (9.0, "F#5", 0.75, 0.92), (9.75, "E5", 1.0, 0.94), (10.75, "F#5", 1.0, 0.96),
        (12.0, "G5", 1.0, 0.96), (13.0, "A5", 0.75, 0.98), (13.75, "A5", 1.85, 0.98),
    ]
    counter_str = [
        (0.0, "D5", 2.0, 0.74), (2.0, "C#5", 1.8, 0.72),
        (4.0, "B4", 2.0, 0.74), (6.0, "A4", 1.8, 0.72),
        (8.0, "G4", 2.0, 0.75), (10.0, "A4", 1.8, 0.74),
        (12.0, "B4", 2.0, 0.75), (14.0, "C#5", 1.8, 0.74),
    ]

    sections = [
        ("intro", 0, 8, prog_intro),
        ("A", 8, 12, prog_a),
        ("B", 20, 10, prog_b),
        ("bridge", 30, 10, prog_bridge),
        ("A2", 40, 12, prog_a),
        ("coda", 52, 8, prog_intro),
    ]

    for sec_name, start_b, length_b, prog in sections:
        for i in range(length_b):
            bar = start_b + i
            ch_names, root_s = prog[i % len(prog)]
            _, next_root_s = prog[(i + 1) % len(prog)]
            ch = _parse_chord(ch_names)
            root_m = note_name_to_midi(root_s)
            next_m = note_name_to_midi(next_root_s)

            # Lush string ensemble pad
            pad_amp = {"intro": 0.18, "A": 0.21, "B": 0.25, "bridge": 0.24, "A2": 0.26, "coda": 0.18}[sec_name]
            tb.add_chord_pad("string_pad", ch, bar * 4.0, 4.25, pad_amp, spread=0.64)

            # Transparent glass acoustic guitar arpeggio
            arp_amp = {"intro": 0.21, "A": 0.19, "B": 0.20, "bridge": 0.17, "A2": 0.21, "coda": 0.17}[sec_name]
            _schedule_bar_arp(tb, "glass_guitar", bar, ch, "16th_guitar", arp_amp)

            if not (sec_name == "intro" and i < 2):
                b_amp = 0.24 if sec_name in ("A", "B", "A2") else 0.18
                _schedule_bass_bar(tb, "bass_warm", bar, root_m, next_m, "clean_drive", b_amp)

            is_fill = (i == length_b - 1 and sec_name in ("intro", "A", "B", "bridge"))
            if sec_name == "intro":
                _schedule_drums_bar(tb, bar, "soft_pulse", 0.42 + 0.08 * i, is_fill=is_fill)
            elif sec_name == "coda":
                _schedule_drums_bar(tb, bar, "soft_pulse", max(0.12, 0.62 - 0.08 * i), is_fill=False)
            elif sec_name == "bridge":
                _schedule_drums_bar(tb, bar, "soft_pulse" if i < 4 else "acoustic00s", 0.72, is_fill=is_fill)
            else:
                _schedule_drums_bar(tb, bar, "acoustic00s", 0.92 if sec_name in ("B", "A2") else 0.80, is_fill=is_fill)

        if sec_name == "intro":
            _schedule_melody_phrase(tb, "glass_guitar", start_b + 4, mel_a1[:8], 0.25, -0.14)
        elif sec_name == "A":
            _schedule_melody_phrase(tb, "bell_lead", start_b, mel_a1, 0.27, -0.14)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, mel_a2, 0.28, -0.14)
            _schedule_melody_phrase(tb, "glass_guitar", start_b + 8, mel_a1, 0.27, 0.16)
        elif sec_name == "B":
            _schedule_melody_phrase(tb, "bell_lead", start_b, mel_b, 0.29, -0.12)
            _schedule_melody_phrase(tb, "string_pad", start_b, counter_str, 0.23, 0.36)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, mel_a2, 0.28, -0.10)
            _schedule_melody_phrase(tb, "string_pad", start_b + 4, counter_str, 0.23, 0.36)
            _schedule_melody_phrase(tb, "glass_guitar", start_b + 8, mel_a1[:7], 0.24, -0.15)
        elif sec_name == "bridge":
            _schedule_melody_phrase(tb, "string_pad", start_b, solo_bridge, 0.28, 0.08)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, mel_b, 0.27, -0.14)
            _schedule_melody_phrase(tb, "glass_guitar", start_b + 8, mel_a2[:7], 0.25, 0.14)
        elif sec_name == "A2":
            _schedule_melody_phrase(tb, "bell_lead", start_b, mel_a1, 0.28, -0.18)
            _schedule_melody_phrase(tb, "glass_guitar", start_b, mel_a1, 0.21, 0.20)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, mel_a2, 0.29, -0.16)
            _schedule_melody_phrase(tb, "string_pad", start_b + 4, counter_str, 0.24, 0.34)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 8, mel_a2, 0.27, 0.0)
        elif sec_name == "coda":
            _schedule_melody_phrase(tb, "glass_guitar", start_b, mel_a1[:8], 0.24, -0.12)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, mel_a2[:5], 0.21, 0.12)
            tb.add_note("bell_lead", note_name_to_midi("D5"), (start_b + 6) * 4.0, 5.8, 0.22, 0.0)

    return tb, 0.25, 1.00


def compose_2010s() -> tuple[StereoTrackBuilder, float, float]:
    """
    2010s: F Major, 124 BPM, 62 bars (~120.00s)
    Modern mobile cloud pluck + deep diving warm sub-pad.
    Sections: Intro(8) -> A(12) -> B(12) -> Bridge(10) -> A'(12) -> Coda(8)
    """
    tb = StereoTrackBuilder(bpm=124.0, total_bars=62, drum_style="cloud", seed=201406)

    prog_intro = [
        (["F3", "A3", "C4", "E4"], "F2"), (["C4", "E4", "G4", "B4"], "C2"),
        (["D3", "F3", "A3", "C4"], "D2"), (["Bb3", "D4", "F4", "A4"], "Bb1"),
    ]
    prog_a = [
        (["F3", "A3", "C4", "E4"], "F2"), (["C4", "E4", "G4", "A4"], "C2"),
        (["D3", "F3", "A3", "C4"], "D2"), (["A3", "C4", "E4", "G4"], "A1"),
        (["Bb3", "D4", "F4", "A4"], "Bb1"), (["F3", "A3", "C4", "E4"], "F2"),
        (["G3", "Bb3", "D4", "F4"], "G2"), (["C4", "E4", "G4", "Bb4"], "C2"),
    ]
    prog_b = [
        (["Bb3", "D4", "F4", "A4"], "Bb1"), (["C4", "E4", "G4", "A4"], "C2"),
        (["A3", "C4", "E4", "G4"], "A1"), (["D3", "F3", "A3", "C4"], "D2"),
        (["G3", "Bb3", "D4", "F4"], "G2"), (["C4", "E4", "G4", "Bb4"], "C2"),
        (["F3", "A3", "C4", "E4"], "F2"), (["F3", "A3", "C4", "G4"], "F2"),
    ]
    prog_bridge = [
        (["D3", "F3", "A3", "C4"], "D2"), (["Bb3", "D4", "F4", "A4"], "Bb1"),
        (["F3", "A3", "C4", "E4"], "F2"), (["C4", "E4", "G4", "A4"], "C2"),
        (["G3", "Bb3", "D4", "F4"], "G2"), (["A3", "C4", "E4", "G4"], "A1"),
        (["Bb3", "D4", "F4", "A4"], "Bb1"), (["C4", "F4", "G4", "Bb4"], "C2"),
    ]

    mel_a1 = [
        (0.0, "A5", 0.75, 0.94), (0.75, "C6", 0.75, 0.98), (1.5, "G5", 1.0, 0.95), (2.5, "F5", 1.25, 0.92),
        (4.0, "A5", 0.75, 0.94), (4.75, "G5", 0.75, 0.90), (5.5, "E5", 1.5, 0.92),
        (8.0, "F5", 0.75, 0.90), (8.75, "G5", 0.75, 0.94), (9.5, "A5", 1.0, 0.98), (10.5, "D5", 1.25, 0.90),
        (12.0, "G5", 1.0, 0.94), (13.0, "A5", 0.75, 0.96), (13.75, "G5", 1.85, 0.95),
    ]
    mel_a2 = [
        (0.0, "C6", 0.75, 0.98), (0.75, "D6", 0.75, 1.0), (1.5, "C6", 1.0, 0.98), (2.5, "A5", 1.25, 0.94),
        (4.0, "Bb5", 0.75, 0.96), (4.75, "A5", 0.75, 0.92), (5.5, "G5", 1.5, 0.94),
        (8.0, "F5", 0.75, 0.92), (8.75, "A5", 0.75, 0.96), (9.5, "C6", 1.0, 1.0), (10.5, "G5", 1.25, 0.94),
        (12.0, "A5", 1.0, 0.96), (13.0, "G5", 0.75, 0.92), (13.75, "F5", 1.9, 0.98),
    ]
    mel_b = [
        (0.0, "D6", 1.0, 1.0), (1.0, "C6", 0.75, 0.96), (1.75, "A5", 1.0, 0.95), (2.75, "C6", 1.0, 0.98),
        (4.0, "E6", 1.25, 1.0), (5.25, "D6", 0.75, 0.95), (6.0, "C6", 1.75, 0.98),
        (8.0, "Bb5", 1.0, 0.96), (9.0, "A5", 0.75, 0.94), (9.75, "G5", 1.0, 0.95), (10.75, "A5", 1.0, 0.96),
        (12.0, "C6", 1.0, 0.98), (13.0, "G5", 0.75, 0.92), (13.75, "A5", 1.85, 0.96),
    ]
    solo_bridge = [
        (0.0, "F5", 1.25, 0.94), (1.25, "G5", 0.75, 0.92), (2.0, "A5", 1.75, 0.98),
        (4.0, "Bb5", 1.0, 0.96), (5.0, "C6", 1.0, 1.0), (6.0, "A5", 1.75, 0.96),
        (8.0, "G5", 1.0, 0.95), (9.0, "A5", 0.75, 0.96), (9.75, "Bb5", 1.0, 0.98), (10.75, "C6", 1.0, 1.0),
        (12.0, "D6", 1.0, 1.0), (13.0, "C6", 0.75, 0.94), (13.75, "G5", 1.85, 0.96),
    ]
    counter_cloud = [
        (0.5, "C5", 1.25, 0.76), (2.25, "A4", 1.25, 0.74),
        (4.5, "D5", 1.25, 0.78), (6.25, "C5", 1.25, 0.76),
        (8.5, "Bb4", 1.25, 0.76), (10.25, "C5", 1.25, 0.78),
        (12.5, "A4", 1.25, 0.76), (14.25, "G4", 1.25, 0.74),
    ]

    sections = [
        ("intro", 0, 8, prog_intro),
        ("A", 8, 12, prog_a),
        ("B", 20, 12, prog_b),
        ("bridge", 32, 10, prog_bridge),
        ("A2", 42, 12, prog_a),
        ("coda", 54, 8, prog_intro),
    ]

    for sec_name, start_b, length_b, prog in sections:
        for i in range(length_b):
            bar = start_b + i
            ch_names, root_s = prog[i % len(prog)]
            _, next_root_s = prog[(i + 1) % len(prog)]
            ch = _parse_chord(ch_names)
            root_m = note_name_to_midi(root_s)
            next_m = note_name_to_midi(next_root_s)

            # Deep diving warm sub-pad
            pad_amp = {"intro": 0.21, "A": 0.23, "B": 0.26, "bridge": 0.25, "A2": 0.27, "coda": 0.20}[sec_name]
            tb.add_chord_pad("deep_sub_pad", ch, bar * 4.0, 4.20, pad_amp, spread=0.62)

            # Modern mobile cloud pluck arp
            arp_amp = {"intro": 0.20, "A": 0.19, "B": 0.21, "bridge": 0.17, "A2": 0.22, "coda": 0.16}[sec_name]
            _schedule_bar_arp(tb, "cloud_pluck", bar, ch, "16th_cloud", arp_amp)

            if not (sec_name == "intro" and i < 2):
                b_amp = 0.26 if sec_name in ("A", "B", "A2") else 0.20
                _schedule_bass_bar(tb, "bass_sub", bar, root_m, next_m, "sub_pulse", b_amp)

            is_fill = (i == length_b - 1 and sec_name in ("intro", "A", "B", "bridge"))
            if sec_name == "intro":
                _schedule_drums_bar(tb, bar, "soft_pulse" if i < 4 else "cloud10s", 0.50 + 0.06 * i, is_fill=is_fill)
            elif sec_name == "coda":
                _schedule_drums_bar(tb, bar, "soft_pulse", max(0.14, 0.66 - 0.08 * i), is_fill=False)
            elif sec_name == "bridge":
                _schedule_drums_bar(tb, bar, "soft_pulse" if i < 4 else "cloud10s", 0.74, is_fill=is_fill)
            else:
                _schedule_drums_bar(tb, bar, "cloud10s", 0.94 if sec_name in ("B", "A2") else 0.84, is_fill=is_fill)

        if sec_name == "intro":
            _schedule_melody_phrase(tb, "cloud_pluck", start_b + 4, mel_a1[:8], 0.25, -0.16)
        elif sec_name == "A":
            _schedule_melody_phrase(tb, "cloud_pluck", start_b, mel_a1, 0.30, -0.14)
            _schedule_melody_phrase(tb, "cloud_pluck", start_b + 4, mel_a2, 0.31, -0.14)
            _schedule_melody_phrase(tb, "mobile_lead", start_b + 8, mel_a1, 0.26, 0.15)
        elif sec_name == "B":
            _schedule_melody_phrase(tb, "mobile_lead", start_b, mel_b, 0.29, -0.12)
            _schedule_melody_phrase(tb, "cloud_pluck", start_b, counter_cloud, 0.22, 0.38)
            _schedule_melody_phrase(tb, "mobile_lead", start_b + 4, mel_a2, 0.28, -0.12)
            _schedule_melody_phrase(tb, "cloud_pluck", start_b + 4, counter_cloud, 0.22, 0.38)
            _schedule_melody_phrase(tb, "mobile_lead", start_b + 8, mel_b, 0.29, -0.10)
        elif sec_name == "bridge":
            _schedule_melody_phrase(tb, "mobile_lead", start_b, solo_bridge, 0.30, 0.06)
            _schedule_melody_phrase(tb, "cloud_pluck", start_b + 4, mel_b, 0.28, -0.16)
            _schedule_melody_phrase(tb, "mobile_lead", start_b + 8, mel_a2[:7], 0.25, 0.12)
        elif sec_name == "A2":
            _schedule_melody_phrase(tb, "cloud_pluck", start_b, mel_a1, 0.29, -0.18)
            _schedule_melody_phrase(tb, "mobile_lead", start_b, mel_a1, 0.21, 0.18)
            _schedule_melody_phrase(tb, "cloud_pluck", start_b + 4, mel_a2, 0.30, -0.16)
            _schedule_melody_phrase(tb, "mobile_lead", start_b + 4, counter_cloud, 0.22, 0.34)
            _schedule_melody_phrase(tb, "mobile_lead", start_b + 8, mel_a2, 0.28, 0.0)
        elif sec_name == "coda":
            _schedule_melody_phrase(tb, "cloud_pluck", start_b, mel_a1[:8], 0.24, -0.14)
            _schedule_melody_phrase(tb, "cloud_pluck", start_b + 4, mel_a2[:5], 0.21, 0.12)
            tb.add_note("mobile_lead", note_name_to_midi("F5"), (start_b + 6) * 4.0, 5.5, 0.21, 0.0)

    return tb, 0.26, 1.02


def compose_2020s() -> tuple[StereoTrackBuilder, float, float]:
    """
    2020s: A Minor / C Lydian Epic, 112 BPM, 56 bars (~120.00s)
    Sci-fi symphonic widescreen pad + pulsing compute sequencer timbre.
    Sections: Intro(8) -> A(10) -> B(10) -> Bridge(10) -> A'(10) -> Coda(8)
    """
    tb = StereoTrackBuilder(bpm=112.0, total_bars=56, drum_style="scifi", seed=202009)

    prog_intro = [
        (["A3", "C4", "E4", "B4"], "A1"), (["F3", "A3", "C4", "E4"], "F2"),
        (["C4", "E4", "G4", "B4"], "C2"), (["G3", "B3", "D4", "A4"], "G2"),
    ]
    prog_a = [
        (["A3", "C4", "E4", "B4"], "A1"), (["F3", "A3", "C4", "E4"], "F2"),
        (["C4", "E4", "G4", "B4"], "C2"), (["G3", "B3", "D4", "A4"], "G2"),
        (["D3", "F3", "A3", "E4"], "D2"), (["A3", "C4", "E4", "B4"], "A1"),
        (["F3", "A3", "C4", "E4"], "F2"), (["E3", "G#3", "B3", "E4"], "E2"),
    ]
    prog_b = [
        (["F3", "A3", "C4", "E4"], "F2"), (["G3", "B3", "D4", "A4"], "G2"),
        (["A3", "C4", "E4", "B4"], "A1"), (["C4", "E4", "G4", "B4"], "C2"),
        (["D3", "F3", "A3", "E4"], "D2"), (["E3", "G3", "B3", "D4"], "E2"),
        (["F3", "A3", "C4", "G4"], "F2"), (["G3", "B3", "D4", "A4"], "G2"),
    ]
    prog_bridge = [
        (["F3", "A3", "B3", "E4"], "F2"), (["G3", "B3", "D4", "A4"], "G2"),
        (["E3", "G3", "B3", "D4"], "E2"), (["A3", "C4", "E4", "B4"], "A1"),
        (["D3", "F3", "A3", "C4"], "D2"), (["C4", "E4", "G4", "B4"], "C2"),
        (["F3", "A3", "C4", "E4"], "F2"), (["E3", "A3", "B3", "E4"], "E2"),
    ]

    mel_a1 = [
        (0.0, "E5", 1.5, 0.94), (1.5, "G5", 0.5, 0.90), (2.0, "A5", 1.75, 1.0),
        (4.0, "G5", 1.0, 0.94), (5.0, "E5", 1.0, 0.92), (6.0, "C5", 1.8, 0.95),
        (8.0, "D5", 1.0, 0.92), (9.0, "E5", 1.0, 0.96), (10.0, "G5", 1.75, 0.98),
        (12.0, "A5", 1.25, 1.0), (13.25, "G5", 0.75, 0.92), (14.0, "E5", 1.85, 0.95),
    ]
    mel_a2 = [
        (0.0, "A5", 1.25, 0.98), (1.25, "B5", 0.75, 1.0), (2.0, "C6", 1.75, 1.0),
        (4.0, "B5", 1.0, 0.96), (5.0, "A5", 1.0, 0.94), (6.0, "G5", 1.8, 0.95),
        (8.0, "F5", 1.0, 0.94), (9.0, "G5", 1.0, 0.96), (10.0, "A5", 1.75, 0.98),
        (12.0, "B5", 1.25, 0.98), (13.25, "A5", 0.75, 0.94), (14.0, "E5", 1.85, 0.96),
    ]
    mel_b = [
        (0.0, "C6", 1.5, 1.0), (1.5, "B5", 0.5, 0.94), (2.0, "A5", 1.75, 0.98),
        (4.0, "G5", 1.0, 0.95), (5.0, "A5", 1.0, 0.98), (6.0, "B5", 1.8, 1.0),
        (8.0, "C6", 1.25, 1.0), (9.25, "D6", 0.75, 1.0), (10.0, "E6", 1.75, 1.0),
        (12.0, "D6", 1.0, 0.96), (13.0, "C6", 1.0, 0.95), (14.0, "B5", 1.85, 0.96),
    ]
    solo_bridge = [
        (0.0, "B5", 1.75, 0.98), (2.0, "A5", 1.75, 0.95),
        (4.0, "G5", 1.25, 0.94), (5.25, "A5", 0.75, 0.96), (6.0, "B5", 1.8, 0.98),
        (8.0, "C6", 1.5, 1.0), (9.5, "B5", 0.5, 0.94), (10.0, "G5", 1.75, 0.96),
        (12.0, "A5", 1.25, 0.98), (13.25, "G5", 0.75, 0.94), (14.0, "E5", 1.85, 0.96),
    ]
    counter_20s = [
        (0.0, "A4", 2.0, 0.76), (2.0, "B4", 1.8, 0.78),
        (4.0, "C5", 2.0, 0.80), (6.0, "D5", 1.8, 0.78),
        (8.0, "E5", 2.0, 0.80), (10.0, "D5", 1.8, 0.76),
        (12.0, "C5", 2.0, 0.78), (14.0, "B4", 1.8, 0.76),
    ]

    sections = [
        ("intro", 0, 8, prog_intro),
        ("A", 8, 10, prog_a),
        ("B", 18, 10, prog_b),
        ("bridge", 28, 10, prog_bridge),
        ("A2", 38, 10, prog_a),
        ("coda", 48, 8, prog_intro),
    ]

    for sec_name, start_b, length_b, prog in sections:
        for i in range(length_b):
            bar = start_b + i
            ch_names, root_s = prog[i % len(prog)]
            _, next_root_s = prog[(i + 1) % len(prog)]
            ch = _parse_chord(ch_names)
            root_m = note_name_to_midi(root_s)
            next_m = note_name_to_midi(next_root_s)

            # Widescreen symphonic sci-fi pad
            pad_amp = {"intro": 0.22, "A": 0.24, "B": 0.28, "bridge": 0.27, "A2": 0.29, "coda": 0.21}[sec_name]
            tb.add_chord_pad("string_pad", ch, bar * 4.0, 4.35, pad_amp, spread=0.72)

            # Pulsing neural compute 16th sequencer
            arp_amp = {"intro": 0.14, "A": 0.16, "B": 0.19, "bridge": 0.15, "A2": 0.20, "coda": 0.13}[sec_name]
            _schedule_bar_arp(tb, "compute_pulse", bar, ch, "16th_pulse", arp_amp)

            if not (sec_name == "intro" and i < 2):
                b_amp = 0.27 if sec_name in ("A", "B", "A2") else 0.21
                _schedule_bass_bar(tb, "bass_sub", bar, root_m, next_m, "sub_pulse", b_amp)

            is_fill = (i == length_b - 1 and sec_name in ("intro", "A", "B", "bridge"))
            if sec_name == "intro":
                _schedule_drums_bar(tb, bar, "soft_pulse", 0.42 + 0.08 * i, is_fill=is_fill)
            elif sec_name == "coda":
                _schedule_drums_bar(tb, bar, "soft_pulse", max(0.12, 0.62 - 0.08 * i), is_fill=False)
            elif sec_name == "bridge":
                _schedule_drums_bar(tb, bar, "soft_pulse" if i < 4 else "scifi20s", 0.72, is_fill=is_fill)
            else:
                _schedule_drums_bar(tb, bar, "scifi20s", 0.92 if sec_name in ("B", "A2") else 0.82, is_fill=is_fill)

        if sec_name == "intro":
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, mel_a1[:6], 0.23, -0.16)
        elif sec_name == "A":
            _schedule_melody_phrase(tb, "scifi_horn", start_b, mel_a1, 0.29, -0.10)
            _schedule_melody_phrase(tb, "scifi_horn", start_b + 4, mel_a2, 0.30, -0.10)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 8, mel_a1[:6], 0.25, 0.20)
        elif sec_name == "B":
            _schedule_melody_phrase(tb, "scifi_horn", start_b, mel_b, 0.31, -0.08)
            _schedule_melody_phrase(tb, "bell_lead", start_b, counter_20s, 0.21, 0.38)
            _schedule_melody_phrase(tb, "scifi_horn", start_b + 4, mel_a2, 0.30, -0.08)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, counter_20s, 0.21, 0.38)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 8, mel_a1[:6], 0.24, 0.16)
        elif sec_name == "bridge":
            _schedule_melody_phrase(tb, "bell_lead", start_b, solo_bridge, 0.29, 0.10)
            _schedule_melody_phrase(tb, "scifi_horn", start_b + 4, mel_b, 0.30, -0.12)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 8, mel_a2[:6], 0.24, 0.18)
        elif sec_name == "A2":
            _schedule_melody_phrase(tb, "scifi_horn", start_b, mel_a1, 0.30, -0.14)
            _schedule_melody_phrase(tb, "bell_lead", start_b, mel_a1, 0.20, 0.22)
            _schedule_melody_phrase(tb, "scifi_horn", start_b + 4, mel_a2, 0.31, -0.12)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, counter_20s, 0.22, 0.36)
            _schedule_melody_phrase(tb, "scifi_horn", start_b + 8, mel_a1[:6], 0.27, 0.0)
        elif sec_name == "coda":
            _schedule_melody_phrase(tb, "scifi_horn", start_b, mel_a1[:6], 0.24, -0.10)
            _schedule_melody_phrase(tb, "bell_lead", start_b + 4, mel_a2[:5], 0.21, 0.14)
            tb.add_note("scifi_horn", note_name_to_midi("A4"), (start_b + 6) * 4.0, 5.8, 0.22, 0.0)

    return tb, 0.29, 1.05


COMPOSERS: dict[str, Callable[[], tuple[StereoTrackBuilder, float, float]]] = {
    "1980s": compose_1980s,
    "1990s": compose_1990s,
    "2000s": compose_2000s,
    "2010s": compose_2010s,
    "2020s": compose_2020s,
}


def write_stereo_wav_16bit(path: Path, left: list[float], right: list[float]) -> None:
    n = len(left)
    pcm = array.array("h", [0]) * (n * 2)
    scale = 32767.0
    for i in range(n):
        lv = int(round(left[i] * scale))
        rv = int(round(right[i] * scale))
        if lv > 32767:
            lv = 32767
        elif lv < -32768:
            lv = -32768
        if rv > 32767:
            rv = 32767
        elif rv < -32768:
            rv = -32768
        pcm[i * 2] = lv
        pcm[i * 2 + 1] = rv
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def render_era_to_ogg(era_key: str, out_dir: str, ffmpeg_bin: str) -> dict[str, object]:
    t0 = time.perf_counter()
    composer = COMPOSERS[era_key]
    tb, rev_wet, rev_decay = composer()

    l_rev, r_rev = apply_stereo_schroeder_reverb(tb.left, tb.right, wet=rev_wet, decay_scale=rev_decay)
    l_loop, r_loop = wrap_seamless_loop(l_rev, r_rev, tb.loop_samples)
    l_mas, r_mas, rms_db, peak_db = master_loudness(l_loop, r_loop, TARGET_RMS_DB)

    out_path = Path(out_dir) / f"bgm_{era_key}.ogg"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=f"zgc_bgm_{era_key}_") as tmp_dir:
        wav_path = Path(tmp_dir) / f"bgm_{era_key}.wav"
        write_stereo_wav_16bit(wav_path, l_mas, r_mas)
        cmd = [
            ffmpeg_bin,
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(wav_path),
            "-c:a",
            "libvorbis",
            "-q:a",
            "5",
            "-ar",
            "44100",
            "-ac",
            "2",
            str(out_path),
        ]
        subprocess.run(cmd, check=True)

    elapsed = time.perf_counter() - t0
    dur_s = tb.loop_samples / SR
    size_kb = out_path.stat().st_size / 1024.0
    return {
        "era": era_key,
        "path": str(out_path),
        "duration_s": dur_s,
        "rms_db": rms_db,
        "peak_db": peak_db,
        "size_kb": size_kb,
        "elapsed_s": elapsed,
    }


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "godot_v2" / "assets" / "audio"
    ffmpeg_bin = find_ffmpeg()

    req_eras = sys.argv[1:] if len(sys.argv) > 1 else list(COMPOSERS.keys())
    for ek in req_eras:
        if ek not in COMPOSERS:
            print(f"Unknown era key: {ek} (valid: {', '.join(COMPOSERS.keys())})", file=sys.stderr)
            return 2

    print(f"[compose_era_bgm] Rendering {len(req_eras)} stereo 44.1kHz tracks -> {out_dir}")
    print(f"[compose_era_bgm] FFmpeg: {ffmpeg_bin}")
    t_all = time.perf_counter()

    workers = min(len(req_eras), max(1, os.cpu_count() or 1))
    results: list[dict[str, object]] = []
    if workers > 1:
        with concurrent.futures.ProcessPoolExecutor(max_workers=workers) as ex:
            futs = {ex.submit(render_era_to_ogg, ek, str(out_dir), ffmpeg_bin): ek for ek in req_eras}
            for fut in concurrent.futures.as_completed(futs):
                results.append(fut.result())
    else:
        for ek in req_eras:
            results.append(render_era_to_ogg(ek, str(out_dir), ffmpeg_bin))

    results.sort(key=lambda r: str(r["era"]))
    for r in results:
        print(
            f"  [OK] bgm_{r['era']}.ogg : {r['duration_s']:.2f}s | 44100Hz 2ch | "
            f"RMS {r['rms_db']:.2f} dB | Peak {r['peak_db']:.2f} dBFS | "
            f"{r['size_kb']:.1f} KB ({r['elapsed_s']:.1f}s)"
        )
    print(f"[compose_era_bgm] All {len(results)} tracks complete in {time.perf_counter() - t_all:.1f}s.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
