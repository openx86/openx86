"""Read-only hexadecimal, ASCII and binary view of a recorded memory snapshot."""

from __future__ import annotations

from PyQt5 import QtCore, QtWidgets

from ..memory_view import MemoryUnavailable, MemoryView, Region, Segment


def _number(fields: dict, key: str) -> int:
    value = fields.get(key)
    if value is None:
        raise MemoryUnavailable(f"{key} is unavailable in this snapshot")
    if isinstance(value, int):
        return value
    return int(str(value), 16)


def _segment(fields: dict, name: str) -> Segment:
    prefix = f"cpu.{name.lower()}"
    if prefix + ".descriptor" in fields:
        descriptor = _number(fields, prefix + ".descriptor")
        base = (((descriptor >> 24) & 0xFF) << 24) | ((descriptor & 0xFF) << 16) | ((descriptor >> 48) & 0xFFFF)
        limit = (((descriptor >> 16) & 0xF) << 16) | ((descriptor >> 32) & 0xFFFF)
        if descriptor & (1 << 23):
            limit = (limit << 12) | 0xFFF
        return Segment(base, limit, valid=bool(descriptor & (1 << 15)),
                       expand_down=bool(descriptor & (1 << 12)) and not bool(descriptor & (1 << 11))
                       and bool(descriptor & (1 << 10)),
                       default_32=bool(descriptor & (1 << 22)))
    return Segment(_number(fields, prefix + ".base"), _number(fields, prefix + ".limit"),
                   valid=bool(_number(fields, prefix + ".valid")),
                   expand_down=bool(_number(fields, prefix + ".expand_down")),
                   default_32=bool(_number(fields, prefix + ".default_32")))


class MemoryWidget(QtWidgets.QWidget):
    """Display bytes only from recorded regions; never access the guest bus."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self.view = MemoryView([])
        self.fields = {}
        self._resolved_mode = None
        self.base = 0
        self.values = {}
        layout = QtWidgets.QVBoxLayout(self)
        row = QtWidgets.QHBoxLayout()
        self.space = QtWidgets.QComboBox()
        self.space.addItem("Physical Address", "physical")
        self.space.addItem("CPU Linear Address", "linear")
        for segment in ("CS", "DS", "ES", "FS", "GS", "SS"):
            self.space.addItem(f"{segment}:Offset", segment)
        self.address = QtWidgets.QLineEdit("00000000")
        self.address.setToolTip("Hexadecimal address or segment offset")
        self.binary = QtWidgets.QCheckBox("Contiguous Binary")
        jump = QtWidgets.QPushButton("Jump")
        row.addWidget(self.space)
        row.addWidget(self.address)
        row.addWidget(jump)
        row.addWidget(self.binary)
        layout.addLayout(row)
        self.status = QtWidgets.QLabel("No memory data available to inspect")
        self.status.setObjectName("MonoLabel")
        layout.addWidget(self.status)
        self.table = QtWidgets.QTableWidget(16, 18)
        self.table.setObjectName("MonoTable")
        self.table.setHorizontalHeaderLabels(["Address"] + [f"{i:X}" for i in range(16)] + ["ASCII"])
        self.table.setEditTriggers(QtWidgets.QAbstractItemView.NoEditTriggers)
        self.table.verticalHeader().setVisible(False)
        self.table.horizontalHeader().setSectionResizeMode(QtWidgets.QHeaderView.Interactive)
        self.table.horizontalHeader().setStretchLastSection(True)
        layout.addWidget(self.table)
        self.selected = QtWidgets.QLabel("Selected Byte: —")
        self.selected.setObjectName("MonoLabel")
        layout.addWidget(self.selected)
        jump.clicked.connect(self._jump)
        self.address.returnPressed.connect(self._jump)
        self.space.currentIndexChanged.connect(self.refresh)
        self.binary.toggled.connect(self.refresh)
        self.table.cellClicked.connect(self._select)
        self.refresh()

    def set_snapshot(self, cycle: int, fields: dict, regions: dict[str, bytes], *, refresh: bool = True) -> None:
        self._resolved_mode = None
        mapped = []
        for name, data in regions.items():
            try:
                base, label = name.split(":", 1)
                mapped.append(Region(int(base, 16), data, label))
            except (ValueError, TypeError):
                continue
        try:
            a20_enabled = bool(_number(fields, "cpu.a20")) if "cpu.a20" in fields else True
        except (TypeError, ValueError):
            a20_enabled = True
        self.view = MemoryView(mapped, a20_enabled=a20_enabled)
        self.fields = fields
        self.status.setText(f"Cycle {cycle:,} · {len(mapped)} memory region(s)" if mapped else "No memory data available to inspect")
        if refresh:
            self.refresh()

    def set_resolved_window(self, cycle: int, mode: str, regions: dict[str, bytes]) -> None:
        self.set_snapshot(cycle, {"cpu.a20": "1"}, regions, refresh=False)
        self._resolved_mode = mode
        self.refresh()

    def clear_snapshot(self) -> None:
        self.set_snapshot(0, {}, {})

    def _jump(self) -> None:
        try:
            value = int(self.address.text().strip(), 16)
            if not 0 <= value <= 0xFFFFFFFF:
                raise ValueError
        except ValueError:
            self.status.setText("Enter a valid 32-bit hexadecimal address")
            return
        self.base = value
        self.refresh()

    def _read(self, addr: int) -> int:
        mode = self.space.currentData()
        if mode == "physical" or mode == self._resolved_mode:
            return self.view.read_physical(addr, 1)[0]
        cr0 = _number(self.fields, "cpu.cr0")
        cr3 = _number(self.fields, "cpu.cr3")
        cr4 = _number(self.fields, "cpu.cr4")
        if mode == "linear":
            return self.view.read_linear(addr, 1, cr0=cr0, cr3=cr3, cr4=cr4)[0]
        if not (cr0 & 1) or (_number(self.fields, "cpu.eflags") & (1 << 17)):
            selector = _number(self.fields, f"cpu.{mode.lower()}.selector")
            segment = Segment(selector << 4, 0xFFFFFFFF)
        else:
            segment = _segment(self.fields, mode)
        return self.view.read_segmented(segment, addr, 1, cr0=cr0, cr3=cr3, cr4=cr4)[0]

    def refresh(self, *_args) -> None:
        self.values.clear()
        self.selected.setText("Selected Byte: —")
        binary = self.binary.isChecked()
        header = self.table.horizontalHeader()
        metrics = self.table.fontMetrics()
        width = metrics.horizontalAdvance("00000000" if binary else "00") + 14
        if self.table.property("byteWidth") != width:
            self.table.setProperty("byteWidth", width)
            header.resizeSection(0, metrics.horizontalAdvance("00000000") + 16)
            for col in range(1, 17):
                header.resizeSection(col, width)

        def set_text(row, col, text):
            item = self.table.item(row, col)
            if item is None:
                item = QtWidgets.QTableWidgetItem(text)
                if 1 <= col <= 16:
                    item.setTextAlignment(QtCore.Qt.AlignCenter)
                self.table.setItem(row, col, item)
            elif item.text() != text:
                item.setText(text)

        self.table.setUpdatesEnabled(False)
        try:
            for row in range(16):
                start = self.base + row * 16
                set_text(row, 0, f"{start:08X}")
                chars = []
                for col in range(16):
                    try:
                        value = self._read(start + col)
                        self.values[(row, col + 1)] = value
                        text = f"{value:08b}" if binary else f"{value:02X}"
                        chars.append(chr(value) if 32 <= value <= 126 else ".")
                    except (MemoryUnavailable, ValueError, OverflowError):
                        text = "????????" if binary else "??"
                        chars.append("·")
                    set_text(row, col + 1, text)
                set_text(row, 17, "".join(chars))
        finally:
            self.table.setUpdatesEnabled(True)

    def _select(self, row: int, col: int) -> None:
        value = self.values.get((row, col))
        if value is None:
            self.selected.setText("Selected Byte: unavailable")
        else:
            char = chr(value) if 32 <= value <= 126 else "."
            self.selected.setText(f"Selected Byte: {value:02X}h = {value:08b}b = {char!r}")
