#!/usr/bin/env python3
"""EDA-style custom widgets: VGA monitor, waveform-like timeline, thumbnail strip, library rows, log highlighter, toasts."""

from __future__ import annotations

import bisect
import math
import re
import time
from typing import Any

from PyQt5 import QtCore, QtGui, QtWidgets
from PyQt5.QtCore import Qt, pyqtSignal

from .theme import (
    current_font_size,
    current_theme,
    event_color,
    palette,
    ui_font,
)

_HTML_ESCAPE = re.compile(r"[<>&]")


class VgaMonitor(QtWidgets.QFrame):
    """Crisp VGA monitor canvas with optional CRT scanline / vignette overlay.

    Status readouts live in the inspector panel, so the video area stays clean.
    Scaled frames and overlays are cached to keep repaints cheap during playback.
    """

    double_clicked = pyqtSignal()
    zoom_changed = pyqtSignal(str)

    def __init__(self, scanlines: bool = True, zoom: str = "fit", parent=None):
        super().__init__(parent)
        self.setObjectName("Monitor")
        self.setMinimumSize(320, 220)
        self.setSizePolicy(QtWidgets.QSizePolicy.Expanding, QtWidgets.QSizePolicy.Expanding)
        self._frame: QtGui.QImage | None = None
        self._source_w, self._source_h = 640, 480
        self._scanlines = scanlines
        self._zoom = zoom
        self._live = False
        self._scaled_key: tuple[int, int, int] | None = None
        self._scaled_image: QtGui.QImage | None = None
        self._overlay_cache: tuple[int, int, QtGui.QPixmap] | None = None
        self.set_theme(current_theme())

    def set_theme(self, theme: str) -> None:
        c = palette(theme)
        self.setStyleSheet(
            f"QFrame#Monitor {{ background: {c['monitor']}; border: 1px solid {c['border_strong']}; }}"
        )
        self._overlay_cache = None
        self.update()

    def set_source_size(self, width: int, height: int) -> None:
        self._source_w = max(1, int(width))
        self._source_h = max(1, int(height))
        self._scaled_key = None
        self.updateGeometry()
        self.update()

    def set_frame(self, image: QtGui.QImage | None) -> None:
        if image is self._frame:
            return
        self._frame = image
        self._scaled_key = None
        if image is not None and not image.isNull():
            self._source_w, self._source_h = image.width(), image.height()
        self.update()

    def set_live(self, live: bool) -> None:
        self._live = bool(live)
        self.update()

    def set_scanlines(self, enabled: bool) -> None:
        enabled = bool(enabled)
        if enabled == self._scanlines:
            return
        self._scanlines = enabled
        self._overlay_cache = None
        self.update()

    def set_zoom(self, mode: str) -> None:
        if mode == self._zoom:
            return
        self._zoom = mode
        self._scaled_key = None
        self.updateGeometry()
        self.update()

    def zoom(self) -> str:
        return self._zoom

    def sizeHint(self) -> QtCore.QSize:
        if self._zoom in ("1x", "2x"):
            factor = 1 if self._zoom == "1x" else 2
            return QtCore.QSize(self._source_w * factor + 20, self._source_h * factor + 20)
        return QtCore.QSize(760, 570)

    def _frame_rect(self) -> QtCore.QRect:
        avail = self.contentsRect().adjusted(6, 6, -6, -6)
        if avail.isEmpty():
            return QtCore.QRect()
        aspect = self._source_w / max(1, self._source_h)
        if self._zoom in ("1x", "2x"):
            factor = 1 if self._zoom == "1x" else 2
            w, h = self._source_w * factor, self._source_h * factor
            x = avail.x() + max(0, (avail.width() - w) // 2)
            y = avail.y() + max(0, (avail.height() - h) // 2)
            return QtCore.QRect(x, y, min(w, avail.width()), min(h, avail.height()))
        w, h = avail.width(), avail.height()
        if w / h > aspect:
            w = int(h * aspect)
        else:
            h = int(w / aspect)
        return QtCore.QRect(avail.x() + (avail.width() - w) // 2,
                            avail.y() + (avail.height() - h) // 2, w, h)

    def _overlay(self, size: QtCore.QSize) -> QtGui.QPixmap | None:
        if not self._scanlines or size.isEmpty():
            return None
        if self._overlay_cache and self._overlay_cache[0] == size.width() and self._overlay_cache[1] == size.height():
            return self._overlay_cache[2]
        pix = QtGui.QPixmap(size)
        pix.fill(Qt.transparent)
        painter = QtGui.QPainter(pix)
        painter.setPen(QtGui.QPen(QtGui.QColor(0, 0, 0, 58), 1))
        y = 0
        while y < size.height():
            painter.drawLine(0, y, size.width(), y)
            y += 3
        radial = QtGui.QRadialGradient(
            QtCore.QPointF(size.width() / 2, size.height() / 2),
            max(size.width(), size.height()) * 0.68,
        )
        radial.setColorAt(0.55, QtGui.QColor(0, 0, 0, 0))
        radial.setColorAt(1.0, QtGui.QColor(0, 0, 0, 92))
        painter.fillRect(QtCore.QRect(0, 0, size.width(), size.height()), radial)
        painter.end()
        self._overlay_cache = (size.width(), size.height(), pix)
        return pix

    def _scaled(self, rect: QtCore.QRect) -> QtGui.QImage | None:
        frame = self._frame
        if frame is None or frame.isNull() or rect.isEmpty():
            return None
        key = (frame.cacheKey(), rect.width(), rect.height())
        if key != self._scaled_key or self._scaled_image is None:
            self._scaled_image = frame.scaled(rect.size(), Qt.IgnoreAspectRatio, Qt.FastTransformation)
            self._scaled_key = key
        return self._scaled_image

    def paintEvent(self, _event) -> None:
        painter = QtGui.QPainter(self)
        c = palette(current_theme())
        painter.fillRect(self.rect(), QtGui.QColor(c["monitor"]))
        rect = self._frame_rect()
        if not rect.isEmpty():
            scaled = self._scaled(rect)
            if scaled is not None:
                painter.drawImage(rect.topLeft(), scaled)
                overlay = self._overlay(rect.size())
                if overlay:
                    painter.drawPixmap(rect.topLeft(), overlay)
            else:
                painter.setPen(QtGui.QColor(c["border"]))
                painter.drawRect(rect)
                painter.setPen(QtGui.QColor(c["dim"]))
                painter.setFont(ui_font(current_font_size() + 1, bold=True, mono=True))
                painter.drawText(rect, Qt.AlignCenter, "NO SIGNAL")
            painter.setPen(QtGui.QPen(QtGui.QColor(c["border_strong"]), 1))
            painter.drawRect(rect)
        painter.end()

    def mouseDoubleClickEvent(self, _event) -> None:
        self.double_clicked.emit()


class TimelineWidget(QtWidgets.QWidget):
    """Waveform-viewer style cursor timeline with ruler, markers and cursor readout.

    Tick lines, frame markers and event flags are cached per (manifest, width, theme)
    so 60 Hz playback repaints only draw precomputed primitives.
    """

    scrub_requested = pyqtSignal(float)
    step_requested = pyqtSignal(int)
    frame_step_requested = pyqtSignal(int)

    RULER_H = 28
    TRACK_TOP = 32
    TRACK_H = 26
    READOUT_TOP = 62

    def __init__(self, theme: str = "light", snap: bool = True, parent=None):
        super().__init__(parent)
        self.setObjectName("Timeline")
        self.setMinimumHeight(92)
        self.setSizePolicy(QtWidgets.QSizePolicy.Expanding, QtWidgets.QSizePolicy.Fixed)
        self.setMouseTracking(True)
        self._theme = theme
        self._colors = palette(theme)
        self._manifest: dict[str, Any] | None = None
        self._cycle = 0.0
        self._snap = snap
        self._dragging = False
        self._hover_x: int | None = None
        self._hover_y: int | None = None
        self._cache_key: tuple[int, int, str] | None = None
        self._ticks: list[tuple[int, bool, str | None]] = []
        self._frame_marks: list[int] = []
        self._event_marks: list[tuple[int, str]] = []
        self._frame_starts: list[int] = []

    def set_theme(self, theme: str) -> None:
        self._theme = theme
        self._colors = palette(theme)
        self._cache_key = None
        self.update()

    def set_snap(self, enabled: bool) -> None:
        self._snap = bool(enabled)

    def set_manifest(self, manifest: dict[str, Any] | None) -> None:
        self._manifest = manifest
        self._cycle = 0.0
        self._cache_key = None
        self.update()

    def set_cycle(self, cycle: float) -> None:
        cycle = float(cycle)
        if cycle == self._cycle:
            return
        self._cycle = cycle
        self.update()

    def _total(self) -> int:
        if not self._manifest:
            return 1
        return max(1, int(self._manifest.get("timebase", {}).get("total_cycles", 1)))

    def _cps(self) -> int:
        if not self._manifest:
            return 1_000_000
        return max(1, int(self._manifest.get("timebase", {}).get("cycles_per_second", 1_000_000)))

    def _track_rect(self) -> QtCore.QRect:
        return QtCore.QRect(10, self.TRACK_TOP, max(1, self.width() - 20), self.TRACK_H)

    def _x_for_cycle(self, cycle: float) -> float:
        track = self._track_rect()
        return track.x() + track.width() * max(0.0, min(1.0, cycle / self._total()))

    def _cycle_for_x(self, x: float) -> float:
        track = self._track_rect()
        ratio = max(0.0, min(1.0, (x - track.x()) / max(1, track.width())))
        return ratio * self._total()

    def sizeHint(self) -> QtCore.QSize:
        return QtCore.QSize(700, 92)

    def _tick_steps(self, track_width: int) -> tuple[float, float]:
        duration = self._total() / self._cps()
        candidates = (0.1, 0.2, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 1800, 3600)
        major = candidates[-1]
        for step in candidates:
            if step * track_width / max(0.001, duration) >= 76:
                major = step
                break
        if major in (2, 10, 30, 60, 120, 300, 600, 1800, 3600):
            return major, major / 5
        if major == 15:
            return major, major / 3
        return major, major / 2

    def _ensure_cache(self) -> None:
        manifest = self._manifest
        key = (id(manifest), self.width(), self._theme)
        if key == self._cache_key:
            return
        self._cache_key = key
        self._ticks = []
        self._frame_marks = []
        self._event_marks = []
        self._frame_starts = []
        if not manifest:
            return
        track = self._track_rect()
        total = self._total()
        cps = self._cps()
        duration = total / cps
        major, minor = self._tick_steps(track.width())
        seen_labels: set[int] = set()
        minor_count = int(math.floor(duration / minor)) + 1
        for idx in range(minor_count + 2):
            t = idx * minor
            if t > duration + 1e-9:
                break
            x = int(round(self._x_for_cycle(min(total, t * cps))))
            if x < track.x() - 1 or x > track.right() + 1:
                continue
            is_major = abs((t / major) - round(t / major)) < 1e-6
            label = None
            if is_major:
                bucket = int(round(t / major))
                if bucket not in seen_labels:
                    seen_labels.add(bucket)
                    label = f"{t:g}s" if major >= 1 else f"{t:.1f}s"
            self._ticks.append((x, is_major, label))

        frames = manifest.get("frames", [])
        starts: set[int] = set()
        for frame in frames:
            if not frame.get("changed"):
                continue
            start = int(frame.get("start_cycle", frame.get("cycle", 0)))
            starts.add(start)
            fx = int(round(self._x_for_cycle(start)))
            if track.x() - 2 <= fx <= track.right() + 2:
                self._frame_marks.append(fx)
        self._frame_starts = sorted(starts)

        seen_x: set[int] = set()
        for event in manifest.get("events", []):
            ex = int(round(self._x_for_cycle(event.get("cycle", 0))))
            if ex in seen_x or ex < track.x() or ex > track.right():
                continue
            seen_x.add(ex)
            self._event_marks.append((ex, event_color(event.get("kind", "note"), self._theme)))

    def paintEvent(self, _event) -> None:
        painter = QtGui.QPainter(self)
        c = self._colors
        fs = current_font_size()
        painter.fillRect(self.rect(), QtGui.QColor(c["bg1"]))
        track = self._track_rect()
        ruler = QtCore.QRect(0, 0, self.width(), self.RULER_H)

        # Ruler band.
        painter.fillRect(ruler, QtGui.QColor(c["bg2"]))
        painter.setPen(QtGui.QPen(QtGui.QColor(c["border_strong"]), 1))
        painter.drawLine(0, ruler.bottom(), self.width(), ruler.bottom())
        # Track background.
        painter.fillRect(track, QtGui.QColor(c["alt"]))
        painter.setPen(QtGui.QPen(QtGui.QColor(c["border"]), 1))
        painter.drawRect(track)

        if not self._manifest:
            painter.setPen(QtGui.QColor(c["muted"]))
            painter.setFont(ui_font(fs - 1, mono=True))
            painter.drawText(track, Qt.AlignCenter, "NO RECORDING LOADED")
            self._draw_readout(painter, None)
            painter.end()
            return

        self._ensure_cache()
        total = self._total()
        cps = self._cps()
        duration = total / cps
        label_font = ui_font(max(8, fs - 3), mono=True)
        metrics = QtGui.QFontMetrics(label_font)

        for x, is_major, label in self._ticks:
            tick_h = 9 if is_major else 5
            painter.setPen(QtGui.QPen(QtGui.QColor(c["border_strong" if is_major else "border"]), 1))
            painter.drawLine(x, ruler.bottom() - tick_h, x, ruler.bottom())
            if is_major:
                painter.setPen(QtGui.QPen(QtGui.QColor(c["grid"]), 1))
                painter.drawLine(x, track.y() + 1, x, track.bottom() - 1)
                if label:
                    painter.setFont(label_font)
                    tw = metrics.horizontalAdvance(label)
                    lx = min(max(2, x + 3), self.width() - tw - 4)
                    painter.setPen(QtGui.QColor(c["muted"]))
                    painter.drawText(lx, ruler.y() + metrics.ascent() + 3, label)

        # Current second band and played region.
        second = min(int(duration), int(self._cycle // cps))
        start_x = self._x_for_cycle(second * cps)
        end_x = self._x_for_cycle(min(total, (second + 1) * cps))
        band = QtGui.QColor(c["accent_soft"])
        band.setAlpha(170)
        painter.fillRect(
            QtCore.QRect(int(start_x) + 1, track.y() + 1,
                         max(1, int(end_x - start_x) - 1), track.height() - 1),
            band,
        )
        px = self._x_for_cycle(self._cycle)
        played = QtGui.QColor(c["accent"])
        played.setAlpha(46)
        painter.fillRect(
            QtCore.QRect(track.x() + 1, track.y() + 1,
                         max(0, int(px - track.x() - 1)), track.height() - 1),
            played,
        )

        # VGA unique-frame change markers along the bottom edge.
        mark_color = QtGui.QColor(c["warn"])
        for fx in self._frame_marks:
            painter.fillRect(QtCore.QRect(fx - 2, track.bottom() - 6, 4, 5), mark_color)

        # Event flags along the top edge (pre-deduplicated per pixel).
        for ex, color_name in self._event_marks:
            color = QtGui.QColor(color_name)
            painter.setPen(QtGui.QPen(color, 1))
            painter.setBrush(color)
            painter.drawPolygon(QtGui.QPolygon([
                QtCore.QPoint(ex, track.y()),
                QtCore.QPoint(ex - 5, track.y() - 7),
                QtCore.QPoint(ex + 5, track.y() - 7),
            ]))
            painter.drawLine(ex, track.y(), ex, track.y() + 11)

        # Hover cursor.
        if self._hover_x is not None and track.x() <= self._hover_x <= track.right():
            painter.setPen(QtGui.QPen(QtGui.QColor(c["muted"]), 1, Qt.DashLine))
            painter.drawLine(self._hover_x, track.y(), self._hover_x, track.bottom())

        # Playhead: marker in lower ruler edge + vertical line through track.
        painter.setPen(QtGui.QPen(QtGui.QColor(c["playhead"]), 2))
        painter.drawLine(int(px), ruler.bottom() - 8, int(px), track.bottom() + 1)
        painter.setPen(QtGui.QPen(QtGui.QColor(c["playhead"]), 1))
        painter.setBrush(QtGui.QColor(c["playhead"]))
        painter.drawPolygon(QtGui.QPolygon([
            QtCore.QPoint(int(px), ruler.bottom()),
            QtCore.QPoint(int(px) - 6, ruler.bottom() - 8),
            QtCore.QPoint(int(px) + 6, ruler.bottom() - 8),
        ]))

        self._draw_readout(painter, track)
        painter.end()

    def _draw_readout(self, painter: QtGui.QPainter, track: QtCore.QRect | None) -> None:
        c = self._colors
        fs = current_font_size()
        top = self.READOUT_TOP if self.height() >= self.READOUT_TOP + 24 else track.bottom() + 6 if track else self.READOUT_TOP
        strip = QtCore.QRect(0, top, self.width(), max(22, self.height() - top))
        painter.fillRect(strip, QtGui.QColor(c["bg2"]))
        painter.setPen(QtGui.QPen(QtGui.QColor(c["border"]), 1))
        painter.drawLine(strip.x(), strip.y(), strip.right(), strip.y())
        painter.setFont(ui_font(max(8, fs - 3), mono=True))
        metrics = painter.fontMetrics()
        baseline = strip.y() + (strip.height() + metrics.ascent() - metrics.descent()) // 2
        if not self._manifest:
            painter.setPen(QtGui.QColor(c["muted"]))
            painter.drawText(12, baseline, "CURSOR  --  |  SPAN  --")
            return
        total = self._total()
        cps = self._cps()
        hovered = self._hover_x is not None and track is not None and track.x() <= self._hover_x <= track.right()
        cycle = self._cycle_for_x(self._hover_x) if hovered else self._cycle
        cycle_i = int(round(cycle))
        cycle_i = max(0, min(total, cycle_i))
        tag = "HOVER" if hovered else "CURSOR"
        left = f"{tag}  T+{cycle_i / cps:.3f}s  |  sec {cycle_i // cps}  |  cycle {cycle_i:,}"
        right = f"SPAN  0 .. {total:,} cyc  |  {total / cps:.3f}s  |  {cps:,} cyc/s"
        painter.setPen(QtGui.QColor(c["text"] if hovered else c["muted"]))
        painter.drawText(12, baseline, left)
        painter.setPen(QtGui.QColor(c["dim"]))
        rw = metrics.horizontalAdvance(right)
        painter.drawText(max(12 + metrics.horizontalAdvance(left) + 12, self.width() - rw - 12), baseline, right)

    def _emit_from_x(self, x: float, force_snap: bool) -> None:
        cycle = self._cycle_for_x(x)
        if self._snap ^ force_snap:
            cycle = round(cycle / self._cps()) * self._cps()
            cycle = min(self._total(), cycle)
        self.scrub_requested.emit(cycle)

    def mousePressEvent(self, event) -> None:
        if event.button() == Qt.LeftButton and self._manifest:
            track = self._track_rect()
            if track.y() - 8 <= event.pos().y() <= track.bottom() + 4:
                self._dragging = True
                self._emit_from_x(event.pos().x(), event.modifiers() & Qt.ShiftModifier != 0)
                event.accept()
                return
        super().mousePressEvent(event)

    def mouseMoveEvent(self, event) -> None:
        self._hover_x = event.pos().x()
        self._hover_y = event.pos().y()
        if self._dragging and self._manifest:
            self._emit_from_x(event.pos().x(), event.modifiers() & Qt.ShiftModifier != 0)
        self.update()
        event.accept()

    def mouseReleaseEvent(self, event) -> None:
        self._dragging = False
        event.accept()

    def leaveEvent(self, _event) -> None:
        self._hover_x = None
        self._hover_y = None
        self.update()

    def wheelEvent(self, event) -> None:
        if not self._manifest:
            return
        delta = 1 if event.angleDelta().y() > 0 else -1
        if event.modifiers() & Qt.ShiftModifier:
            self._ensure_cache()
            starts = self._frame_starts
            if starts:
                idx = bisect.bisect_right(starts, self._cycle) - 1 + delta
                idx = max(0, min(len(starts) - 1, idx))
                self.scrub_requested.emit(float(starts[idx]))
        else:
            self.step_requested.emit(delta)
        event.accept()


class FilmStrip(QtWidgets.QScrollArea):
    """Horizontal thumbnail strip of unique VGA screens (EDA frame browser)."""

    frame_selected = pyqtSignal(float)

    THUMB_W, THUMB_H = 104, 78
    THUMB_BATCH = 6

    def __init__(self, frame_cache, theme: str = "light", parent=None):
        super().__init__(parent)
        self._cache = frame_cache
        self._colors = palette(theme)
        self.setFrameShape(QtWidgets.QFrame.NoFrame)
        self.setWidgetResizable(True)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarAsNeeded)
        self.setVerticalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        self.setMinimumHeight(108)
        self.setMaximumHeight(114)
        self._container = QtWidgets.QWidget()
        self._container.setObjectName("FilmContainer")
        self._layout = QtWidgets.QHBoxLayout(self._container)
        self._layout.setContentsMargins(8, 6, 8, 6)
        self._layout.setSpacing(8)
        self._layout.addStretch(1)
        self.setWidget(self._container)
        self._buttons: list[QtWidgets.QToolButton] = []
        self._entries: list[dict[str, Any]] = []
        self._starts: list[int] = []
        self._active_index = -1
        self._thumb_token = 0
        self._thumb_index = 0
        self._thumb_manifest: dict[str, Any] | None = None
        self._thumbnail_loader = None
        self._thumb_pending = False
        self._thumb_timer = QtCore.QTimer(self)
        self._thumb_timer.setInterval(0)
        self._thumb_timer.timeout.connect(self._load_thumb_batch)

    def set_thumbnail_loader(self, loader) -> None:
        self._thumbnail_loader = loader

    def set_theme(self, theme: str) -> None:
        self._colors = palette(theme)
        self._refresh_styles()

    def _refresh_styles(self) -> None:
        for i, btn in enumerate(self._buttons):
            btn.setStyleSheet(self._button_style(i == self._active_index))

    def _button_style(self, active: bool) -> str:
        c = self._colors
        bg = c["selection"] if active else c["alt"]
        fg = c["accent"] if active else c["muted"]
        border = c["accent"] if active else c["border"]
        weight = "700" if active else "500"
        return (
            f"QToolButton#FilmThumb {{ background: {bg}; color: {fg}; "
            f"border: {2 if active else 1}px solid {border}; "
            f"font-family: 'DejaVu Sans Mono', 'Noto Sans Mono CJK SC', monospace; "
            f"font-size: 8pt; font-weight: {weight}; padding: 3px; }}"
            f"QToolButton#FilmThumb:hover {{ border-color: {c['accent']}; color: {c['text']}; }}"
        )

    def clear(self) -> None:
        self._thumb_timer.stop()
        self._thumb_token += 1
        self._thumb_manifest = None
        for button in self._buttons:
            self._layout.removeWidget(button)
            button.deleteLater()
        self._buttons.clear()
        self._entries.clear()
        self._starts.clear()
        self._active_index = -1

    def set_manifest(self, manifest: dict[str, Any] | None) -> None:
        self.clear()
        if not manifest:
            return
        seen: set[str] = set()
        entries: list[dict[str, Any]] = []
        for frame in manifest.get("frames", []):
            rel = frame.get("image", "")
            if not frame.get("changed") or rel in seen:
                continue
            seen.add(rel)
            entries.append(frame)
        if len(entries) > 120:
            step = math.ceil(len(entries) / 120)
            entries = entries[::step]
        self._entries = entries
        self._starts = [int(f["start_cycle"]) for f in entries]
        self._thumb_manifest = manifest
        cps = max(1, manifest.get("timebase", {}).get("cycles_per_second", 1_000_000))
        for index, frame in enumerate(entries):
            btn = QtWidgets.QToolButton()
            btn.setObjectName("FilmThumb")
            btn.setFixedSize(self.THUMB_W + 14, self.THUMB_H + 28)
            btn.setCursor(Qt.PointingHandCursor)
            btn.setToolTip(
                f"Unique Screen #{index + 1} · Complete Frame #{frame['no']}\n"
                f"cycle {frame['start_cycle']:,} · T+{frame['start_cycle'] / cps:.3f}s"
            )
            btn.setText(f"#{frame['no']:04d}  T+{frame['start_cycle'] / cps:.1f}s")
            btn.setStyleSheet(self._button_style(False))
            btn.clicked.connect(lambda _checked=False, idx=index: self._select(idx))
            self._layout.insertWidget(self._layout.count() - 1, btn)
            self._buttons.append(btn)
        # Decode thumbnails in small event-loop batches so switching recordings never blocks.
        self._thumb_index = 0
        if self._buttons:
            self._thumb_timer.start()

    def _load_thumb_batch(self) -> None:
        manifest = self._thumb_manifest
        if manifest is None:
            self._thumb_timer.stop()
            return
        end = min(len(self._entries), self._thumb_index + self.THUMB_BATCH)
        if self._thumbnail_loader is not None:
            if self._thumb_pending:
                return
            self._thumb_timer.stop()
            self._thumb_pending = True
            token, start = self._thumb_token, self._thumb_index

            def finish(images) -> None:
                self._thumb_pending = False
                if token != self._thumb_token:
                    if self._thumb_manifest is not None:
                        self._thumb_timer.start()
                    return
                for index, image in enumerate(images, start):
                    if image is not None and not image.isNull():
                        self._buttons[index].setIcon(QtGui.QIcon(QtGui.QPixmap.fromImage(image)))
                        self._buttons[index].setIconSize(QtCore.QSize(self.THUMB_W, self.THUMB_H))
                self._thumb_index = end
                if end < len(self._entries):
                    self._thumb_timer.start()

            self._thumbnail_loader(manifest, self._entries[start:end], finish)
            return
        for index in range(self._thumb_index, end):
            frame = self._entries[index]
            btn = self._buttons[index]
            pix = self._cache.pixmap(manifest["id"], frame["image"], self.THUMB_W, self.THUMB_H)
            if pix:
                btn.setIcon(QtGui.QIcon(pix))
                btn.setIconSize(QtCore.QSize(self.THUMB_W, self.THUMB_H))
        self._thumb_index = end
        if end >= len(self._entries):
            self._thumb_timer.stop()

    def _set_active_index(self, index: int) -> None:
        if index == self._active_index:
            return
        previous = self._active_index
        self._active_index = index
        for i in (previous, index):
            if 0 <= i < len(self._buttons):
                self._buttons[i].setStyleSheet(self._button_style(i == index))

    def _select(self, index: int) -> None:
        if 0 <= index < len(self._entries):
            self._set_active_index(index)
            self.frame_selected.emit(float(self._entries[index]["start_cycle"]))

    def set_active_cycle(self, cycle: float) -> None:
        if not self._entries:
            return
        idx = bisect.bisect_right(self._starts, cycle) - 1
        self._set_active_index(idx)


_JOB_STATES = {
    "queued": ("muted", "alt"),
    "compile": ("job_compile", "job_compile_soft"),
    "run": ("job_run", "job_run_soft"),
    "generate": ("job_gen", "job_gen_soft"),
    "complete": ("ok", "ok_soft"),
    "failed": ("err", "err_soft"),
}
_JOB_SPIN_SPEED = {"queued": 140.0, "compile": 300.0, "run": 380.0, "generate": 260.0}


def _fmt_bytes(num: int) -> str:
    value = float(num or 0)
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if value < 1024 or unit == "TB":
            return f"{value:.0f} {unit}" if unit == "B" else f"{value:.1f} {unit}"
        value /= 1024
    return f"{value:.1f} TB"


class RecordingDelegate(QtWidgets.QStyledItemDelegate):
    """EDA browser row: recording summary or live simulation job with animated progress.

    All text is measured and elided against the actual item rect, and the row height
    follows the current font metrics so nothing is clipped horizontally or vertically.
    """

    PAD_X = 12
    PAD_R = 10
    PAD_TOP = 7
    PAD_BOTTOM = 6

    @staticmethod
    def _fonts() -> tuple[QtGui.QFont, QtGui.QFont, QtGui.QFont]:
        fs = current_font_size()
        title = ui_font(fs, bold=True)
        meta = ui_font(max(8, fs - 4), mono=True)
        badge = ui_font(max(8, fs - 3), bold=True, mono=True)
        return title, meta, badge

    @classmethod
    def _recording_height(cls) -> int:
        title_font, meta_font, _ = cls._fonts()
        tm = QtGui.QFontMetrics(title_font)
        mm = QtGui.QFontMetrics(meta_font)
        return cls.PAD_TOP + tm.height() + 2 + 4 * mm.lineSpacing() + cls.PAD_BOTTOM

    @classmethod
    def _job_height(cls) -> int:
        title_font, meta_font, _ = cls._fonts()
        tm = QtGui.QFontMetrics(title_font)
        mm = QtGui.QFontMetrics(meta_font)
        return max(82, cls.PAD_TOP + tm.height() + 2 + mm.lineSpacing() + 6 + 18 + cls.PAD_BOTTOM)

    def sizeHint(self, _option, index) -> QtCore.QSize:
        data = index.data(Qt.UserRole) or {}
        height = self._job_height() if data.get("_kind") == "job" else self._recording_height()
        return QtCore.QSize(240, int(height))

    def paint(self, painter: QtGui.QPainter, option, index) -> None:
        data = index.data(Qt.UserRole) or {}
        if data.get("_kind") == "job":
            self._paint_job(painter, option, data)
        else:
            self._paint_recording(painter, option, index, data)

    def _paint_recording(self, painter: QtGui.QPainter, option, index, data: dict[str, Any]) -> None:
        c = palette(current_theme())
        selected = bool(option.state & QtWidgets.QStyle.State_Selected)
        hovered = bool(option.state & QtWidgets.QStyle.State_MouseOver)
        row = index.row()
        if selected:
            bg = c["selection"]
        elif hovered:
            bg = c["bg3"]
        else:
            bg = c["alt"] if row % 2 else c["bg1"]
        rect = option.rect
        title_font, meta_font, verdict_font = self._fonts()
        painter.save()
        painter.fillRect(rect, QtGui.QColor(bg))
        painter.setPen(QtGui.QPen(QtGui.QColor(c["grid"]), 1))
        painter.drawLine(rect.left(), rect.bottom(), rect.right(), rect.bottom())

        # Verdict badge: right aligned, always inside the item rect.
        verdict = str(data.get("verdict", "UNKNOWN"))
        status_color = c["ok"] if verdict == "PASS" else c["err"] if verdict == "FAIL" else c["warn"]
        painter.fillRect(QtCore.QRect(rect.left(), rect.top() + 1, 4, max(0, rect.height() - 2)), QtGui.QColor(status_color))
        painter.setFont(verdict_font)
        vmetrics = painter.fontMetrics()
        vw = vmetrics.horizontalAdvance(verdict)
        right_edge = rect.right() - self.PAD_R + 1
        verdict_x = max(rect.left() + self.PAD_X, right_edge - vw)
        painter.setPen(QtGui.QColor(status_color))
        painter.drawText(verdict_x, rect.top() + self.PAD_TOP + vmetrics.ascent(), verdict)

        # Title line, elided before the verdict badge.
        left = rect.left() + self.PAD_X
        painter.setFont(title_font)
        metrics = painter.fontMetrics()
        fav = "★ " if data.get("favorite") else ""
        title_available = max(12, verdict_x - 8 - left)
        title = metrics.elidedText(
            fav + str(data.get("title") or data.get("id") or "Recording"),
            Qt.ElideRight,
            title_available,
        )
        painter.setPen(QtGui.QColor(c["text"]))
        painter.drawText(left, rect.top() + self.PAD_TOP + metrics.ascent(), title)

        # Four compact metadata lines; each is elided against the inner rect width.
        painter.setFont(meta_font)
        mmetrics = painter.fontMetrics()
        meta_width = max(12, rect.width() - self.PAD_X - self.PAD_R)
        created = str(data.get("created_at") or "")
        stamp = created[:16].replace("T", " ") if len(created) >= 16 else "—"
        meta_lines = (
            (str(data.get("id", "")), "muted", Qt.ElideMiddle),
            (
                f"{float(data.get('duration_seconds', 0.0)):.2f} s  ·  "
                f"{int(data.get('frames_changed', 0))}/{int(data.get('frames', 0))} f  ·  "
                f"{_fmt_bytes(int(data.get('size_bytes', 0)))}",
                "muted",
                Qt.ElideRight,
            ),
            (
                f"{int(data.get('total_cycles', 0)):,} cyc  ·  "
                f"{int(data.get('cycles_per_second', 0)):,} cyc/s",
                "dim",
                Qt.ElideRight,
            ),
            (stamp, "dim", Qt.ElideRight),
        )
        line_y = rect.top() + self.PAD_TOP + metrics.height() + 2 + mmetrics.ascent()
        for text, color_key, mode in meta_lines:
            painter.setPen(QtGui.QColor(c[color_key]))
            painter.drawText(
                left,
                line_y,
                mmetrics.elidedText(text, mode, meta_width),
            )
            line_y += mmetrics.lineSpacing()
        painter.restore()

    def _paint_job(self, painter: QtGui.QPainter, option, data: dict[str, Any]) -> None:
        snap = data.get("snapshot") or {}
        prog = data.get("progress") or {}
        c = palette(current_theme())
        theme = current_theme()
        rect = option.rect
        title_font, meta_font, badge_font = self._fonts()
        selected = bool(option.state & QtWidgets.QStyle.State_Selected)
        hovered = bool(option.state & QtWidgets.QStyle.State_MouseOver)
        state = str(prog.get("state") or "queued")
        fg_key, soft_key = _JOB_STATES.get(state, ("accent", "accent_soft"))
        fg = c[fg_key]
        soft = c[soft_key]
        active = state in ("queued", "compile", "run", "generate")
        if selected:
            bg = c["selection"]
        elif hovered:
            bg = c["bg3"]
        else:
            bg = c["alt"] if state == "queued" else soft
        now = time.monotonic()
        painter.save()
        painter.fillRect(rect, QtGui.QColor(bg))
        painter.setPen(QtGui.QPen(QtGui.QColor(c["grid"]), 1))
        painter.drawLine(rect.left(), rect.bottom(), rect.right(), rect.bottom())
        painter.fillRect(QtCore.QRect(rect.left(), rect.top(), 4, rect.height()), QtGui.QColor(fg))

        # Spinner: rotating arc for active jobs, static glyph for terminal states.
        spin = QtCore.QRectF(rect.left() + self.PAD_X - 1, rect.top() + self.PAD_TOP, 14, 14)
        if active:
            angle = int((now * _JOB_SPIN_SPEED.get(state, 240.0)) % 360.0)
            ring = QtGui.QColor(fg)
            ring.setAlpha(70)
            pen = QtGui.QPen(ring, 2.0)
            pen.setCapStyle(Qt.RoundCap)
            painter.setPen(pen)
            painter.setBrush(Qt.NoBrush)
            painter.drawEllipse(spin)
            arc_pen = QtGui.QPen(QtGui.QColor(fg), 2.2)
            arc_pen.setCapStyle(Qt.RoundCap)
            painter.setPen(arc_pen)
            painter.drawArc(spin, int(-angle * 16), int(110 * 16))
        else:
            glyph = "✓" if state == "complete" else "✕"
            painter.setFont(ui_font(max(8, current_font_size() - 2), bold=True))
            painter.setPen(QtGui.QColor(fg))
            painter.drawText(spin.toRect(), Qt.AlignCenter, glyph)

        # State badge, right aligned inside the row.
        label = str(prog.get("label") or snap.get("stage") or "Job")
        painter.setFont(badge_font)
        bmetrics = painter.fontMetrics()
        badge_w = min(rect.width() // 2, bmetrics.horizontalAdvance(label) + 14)
        badge_h = bmetrics.height() + 4
        badge_right = rect.right() - self.PAD_R + 1
        badge = QtCore.QRect(badge_right - badge_w, rect.top() + 6, badge_w, badge_h)
        painter.fillRect(badge, QtGui.QColor(fg))
        painter.setPen(QtGui.QColor(c["accent_text"]))
        painter.drawText(badge, Qt.AlignCenter, label)

        # Title, elided before the badge.
        painter.setFont(title_font)
        tmetrics = painter.fontMetrics()
        request = snap.get("request") or {}
        title_text = str(
            snap.get("title") or request.get("title") or snap.get("recording_id") or "Simulation"
        )
        title_x = int(spin.right()) + 7
        title_avail = max(16, badge.left() - title_x - 4)
        painter.setPen(QtGui.QColor(c["text"]))
        painter.drawText(
            title_x,
            rect.top() + self.PAD_TOP + tmetrics.ascent(),
            tmetrics.elidedText(title_text, Qt.ElideRight, title_avail),
        )

        # Stage detail line.
        painter.setFont(meta_font)
        mmetrics = painter.fontMetrics()
        detail = str(prog.get("detail") or snap.get("stage") or "")
        painter.setPen(QtGui.QColor(c["muted"]))
        detail_y = rect.top() + self.PAD_TOP + tmetrics.height() + 2 + mmetrics.ascent()
        painter.drawText(
            rect.left() + self.PAD_X,
            detail_y,
            mmetrics.elidedText(detail, Qt.ElideRight, max(12, rect.width() - self.PAD_X - self.PAD_R)),
        )

        # Progress bar with a moving highlight sweep while the job is active.
        elapsed = float(snap.get("elapsed_seconds", 0.0) or 0.0)
        if state == "failed":
            readout = f"{elapsed:.1f}s"
        elif state == "queued":
            readout = "0%"
        else:
            readout = f"{int(prog.get('percent', 0))}%  ·  {elapsed:.1f}s"
        painter.setFont(ui_font(max(8, current_font_size() - 3), bold=True, mono=True))
        rmetrics = painter.fontMetrics()
        readout_w = min(rect.width() // 2, rmetrics.horizontalAdvance(readout))
        bar_x = rect.left() + self.PAD_X
        bar_h = 8
        bar_y = rect.bottom() - self.PAD_BOTTOM - bar_h - 4
        bar_right = max(bar_x + 24, rect.right() - self.PAD_R + 1 - readout_w - 8)
        bar_w = max(24, bar_right - bar_x)
        track = QtCore.QRect(bar_x, bar_y, bar_w, bar_h)
        painter.fillRect(track, QtGui.QColor(c["bg1"]))
        fraction = max(0.0, min(1.0, float(prog.get("fraction", 0.0))))
        fill_w = int(round(bar_w * fraction))
        if fill_w > 0:
            fill_rect = QtCore.QRect(bar_x, bar_y, fill_w, bar_h)
            painter.fillRect(fill_rect, QtGui.QColor(fg))
            if active:
                phase = (now % 1.3) / 1.3
                stripe_w = max(10, int(fill_w * 0.35))
                stripe_x = bar_x + int(phase * (fill_w + stripe_w)) - stripe_w
                painter.save()
                painter.setClipRect(fill_rect)
                alpha = 58 if theme == "light" else 36
                painter.fillRect(QtCore.QRect(stripe_x, bar_y, stripe_w, bar_h), QtGui.QColor(255, 255, 255, alpha))
                painter.restore()
        painter.setPen(QtGui.QPen(QtGui.QColor(c["border_strong"]), 1))
        painter.setBrush(Qt.NoBrush)
        painter.drawRect(track.adjusted(0, 0, -1, -1))
        painter.setPen(QtGui.QColor(fg if state == "failed" else c["text"]))
        baseline = bar_y + (bar_h + rmetrics.ascent() - rmetrics.descent()) // 2
        painter.drawText(rect.right() - self.PAD_R + 1 - readout_w, baseline, readout)
        painter.restore()


_LOG_RULES = [
    (re.compile(r"^\s*(?:PASS)\b", re.IGNORECASE), "ok", False),
    (re.compile(r"\b(?:FAIL|%Error|%Fatal|Assertion failed|error:)\b", re.IGNORECASE), "err", True),
    (re.compile(r"\b(?:WARN|Warning|WARNING)\b", re.IGNORECASE), "warn", False),
    (re.compile(r"\b(?:TRACE|emulator_vga|emulator:)\b", re.IGNORECASE), "accent", False),
    (re.compile(r"\b(?:INFO)\b", re.IGNORECASE), "purple", False),
]


class LogHighlighter(QtGui.QSyntaxHighlighter):
    """Colorize PASS/FAIL/TRACE/WARN lines in the simulation log viewer."""

    def __init__(self, document, theme: str | None = None):
        super().__init__(document)
        self._theme = theme or current_theme()

    def set_theme(self, theme: str) -> None:
        if theme == self._theme:
            return
        self._theme = theme
        self.rehighlight()

    def highlightBlock(self, text: str) -> None:  # noqa: N802
        c = palette(self._theme)
        for pattern, color_key, bold in _LOG_RULES:
            for match in pattern.finditer(text):
                fmt = QtGui.QTextCharFormat()
                fmt.setForeground(QtGui.QColor(c[color_key]))
                if bold:
                    fmt.setFontWeight(QtGui.QFont.Bold)
                self.setFormat(match.start(), match.end() - match.start(), fmt)


class ElidedLabel(QtWidgets.QLabel):
    """Single-line label that elides its full text to the current width and exposes it as tooltip."""

    def __init__(self, text: str = "", parent=None):
        super().__init__(parent)
        self._full_text = ""
        self.setSizePolicy(QtWidgets.QSizePolicy.Ignored, QtWidgets.QSizePolicy.Preferred)
        self.setMinimumWidth(0)
        self.setText(text)

    def setText(self, text: str) -> None:  # noqa: N802 - Qt API
        self._full_text = str(text)
        self.setToolTip(self._full_text)
        self._refresh_elide()

    def text(self) -> str:
        return self._full_text

    def _refresh_elide(self) -> None:
        available = max(0, self.width())
        shown = self.fontMetrics().elidedText(self._full_text, Qt.ElideRight, available)
        QtWidgets.QLabel.setText(self, shown)

    def resizeEvent(self, event) -> None:  # noqa: N802 - Qt API
        super().resizeEvent(event)
        self._refresh_elide()


class Toast(QtWidgets.QFrame):
    def __init__(self, message: str, kind: str = "info", duration_ms: int = 3600, parent=None):
        super().__init__(parent)
        self.setMaximumWidth(520)
        c = palette(current_theme())
        color = c["ok"] if kind == "success" else c["err"] if kind == "error" else c["warn"] if kind == "warning" else c["accent"]
        self.setStyleSheet(
            f"QFrame {{ background: {c['bg1']}; border: 1px solid {c['border_strong']}; border-left: 5px solid {color}; }} "
            f"QLabel {{ color: {c['text']}; background: transparent; }} "
            f"QPushButton {{ background: transparent; border: none; color: {c['muted']}; padding: 2px 6px; }}"
        )
        layout = QtWidgets.QHBoxLayout(self)
        layout.setContentsMargins(12, 9, 8, 9)
        label = QtWidgets.QLabel(message)
        label.setWordWrap(True)
        layout.addWidget(label, 1)
        close = QtWidgets.QPushButton("✕")
        close.clicked.connect(self.dismiss)
        layout.addWidget(close)
        QtCore.QTimer.singleShot(duration_ms, self.dismiss)

    def dismiss(self) -> None:
        self.hide()
        self.deleteLater()


class ToastHost(QtWidgets.QWidget):
    def __init__(self, parent):
        super().__init__(parent)
        self.setAttribute(Qt.WA_TransparentForMouseEvents, True)
        self._layout = QtWidgets.QVBoxLayout(self)
        self._layout.setAlignment(Qt.AlignTop | Qt.AlignRight)
        self._layout.setContentsMargins(12, 58, 12, 12)

    def show_message(self, message: str, kind: str = "info", duration_ms: int = 3600) -> None:
        toast = Toast(message, kind, duration_ms, self)
        self._layout.addWidget(toast, 0, Qt.AlignRight | Qt.AlignTop)
        toast.show()

    def resizeEvent(self, event) -> None:
        parent = self.parent()
        if parent is not None and self.geometry() != parent.rect():
            self.setGeometry(parent.rect())
        super().resizeEvent(event)
