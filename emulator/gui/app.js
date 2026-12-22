/* OpenX86 Emulator Studio - frontend logic (no external dependencies) */
(() => {
  'use strict';

  const $ = (id) => document.getElementById(id);
  const els = {};
  const STAGE_TITLES = [
    '正在准备仿真环境',
    '正在编译 Verilator 仿真模型',
    '正在运行 RTL 仿真',
    '正在生成录像与时间轴',
    '录制完成',
  ];
  const STAGES = ['准备', '编译', '仿真', '生成录像'];
  const TAB_HINTS = {
    overview: '点击里程碑或画面条目可立即定位到对应 cycle',
    events: '事件按 cycle 排序；整行可点击，定位到事件发生的精确时刻',
    uart: '终端只显示当前回放时刻之前收到的字符；点击右侧行记录可跳转',
    log: 'scripts/sim_tb_verilator.sh 的完整输出（已保存的 sim.log）',
  };
  const FIELD_LABELS = {
    pc: 'PC',
    mode: '运行模式',
    cr0: 'CR0',
    eflags: 'EFLAGS',
    checkpoint: 'POST 检查点',
    post_stage: 'POST 阶段',
    uart_chars: 'UART 字节数',
    vga_frames: '已完成 VGA 帧',
    vga_saved_frames: '已保存唯一画面',
    scene: '场景',
    phase: '换色相位',
    vga_mode: 'VGA 模式',
    vga_timing: 'VGA 时序',
    frame_cycles: '帧周期',
    vram_checksum: '显存校验和',
    pixel_clock: '像素时钟',
  };
  const REASON_LABELS = {
    reset: '复位后的初始快照',
    periodic: '周期采样快照',
    checkpoint: '检查点触发快照',
    frame: '帧完成触发快照',
    final: '仿真结束快照',
  };
  const KIND_LABELS = {
    checkpoint: 'CHECKPOINT',
    milestone: 'MILESTONE',
    system: 'SYSTEM',
    frame: 'FRAME',
    vga_frame: 'VGA UPDATE',
    note: 'NOTE',
    uart_rx: 'UART IN',
    ps2_key: 'PS/2 KEY',
  };
  const KIND_CLASSES = {
    checkpoint: 'eb-checkpoint',
    milestone: 'eb-milestone',
    system: 'eb-system',
    frame: 'eb-frame',
    vga_frame: 'eb-vga_frame',
    note: 'eb-note',
  };

  const state = {
    recordings: [],
    testbenches: [],
    toolchain: {},
    manifest: null,
    recId: null,
    manifestCache: new Map(),
    imageCache: new Map(),
    logCache: new Map(),
    currentCycle: 0,
    playing: false,
    playbackRate: 1,
    lastTs: 0,
    rafId: null,
    lastSlow: 0,
    activeFrame: null,
    activeFrameSrc: '',
    activeState: null,
    activeStateKey: '',
    bands: [],
    activeTab: 'overview',
    dragging: false,
    lastUartKey: '',
    logLoadedFor: null,
    selectedPreset: null,
    formInitialized: false,
    modalView: 'form',
    lastJob: null,
    runningJobId: null,
    jobTimer: null,
    toastTimer: null,
    booted: false,
  };

  // ------------------------------------------------------------------ helpers
  const ESC_MAP = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
  function esc(value) {
    return String(value ?? '').replace(/[&<>"']/g, (ch) => ESC_MAP[ch]);
  }
  function clamp(value, low, high) {
    return Math.min(high, Math.max(low, value));
  }
  function fmt(value) {
    const number = Number(value);
    if (!Number.isFinite(number)) return '—';
    return Math.round(number).toLocaleString('en-US');
  }
  function fmtNumber(value, digits = 3) {
    const number = Number(value);
    return Number.isFinite(number) ? number.toFixed(digits) : '—';
  }
  function txt(value) {
    return value === undefined || value === null || value === '' ? '—' : String(value);
  }
  function formatDateTime(iso) {
    if (!iso) return '—';
    const date = new Date(iso);
    if (Number.isNaN(date.getTime())) return String(iso);
    return date.toLocaleString('zh-CN', { hour12: false });
  }
  function formatHz(hz) {
    const number = Number(hz);
    if (!Number.isFinite(number) || number <= 0) return '—';
    if (number >= 1e9) return `${(number / 1e9).toFixed(3)} GHz`;
    if (number >= 1e6) return `${(number / 1e6).toFixed(3)} MHz`;
    if (number >= 1e3) return `${(number / 1e3).toFixed(3)} kHz`;
    return `${number} Hz`;
  }
  function formatBytes(bytes) {
    const number = Number(bytes);
    if (!Number.isFinite(number) || number < 0) return '—';
    if (number >= 1024 * 1024) return `${(number / 1024 / 1024).toFixed(2)} MB`;
    if (number >= 1024) return `${(number / 1024).toFixed(1)} KB`;
    return `${number} B`;
  }
  function durationShort(seconds) {
    const number = Number(seconds);
    if (!Number.isFinite(number)) return '—';
    return number < 10 ? number.toFixed(2) : number.toFixed(1);
  }
  function storeGet(key) {
    try { return window.localStorage.getItem(key); } catch (_err) { return null; }
  }
  function storeSet(key, value) {
    try { window.localStorage.setItem(key, value); } catch (_err) { /* ignore */ }
  }
  function recordingUrlFor(recId, rel) {
    const parts = String(rel || '').split('/').filter(Boolean).map(encodeURIComponent).join('/');
    return `/recordings/${encodeURIComponent(recId)}/${parts}`;
  }
  function recordingUrl(rel) {
    return recordingUrlFor(state.recId, rel);
  }
  function latestByCycle(items, cycle, key = 'cycle') {
    let lo = 0;
    let hi = items.length - 1;
    let found = -1;
    while (lo <= hi) {
      const mid = (lo + hi) >> 1;
      if (Number(items[mid][key]) <= cycle) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return found >= 0 ? items[found] : null;
  }
  async function api(path, options = {}) {
    const headers = { Accept: 'application/json', ...(options.headers || {}) };
    const init = { ...options, headers };
    if (options.body) headers['Content-Type'] = 'application/json';
    const response = await fetch(path, init);
    const text = await response.text();
    let data = null;
    if (text) {
      try { data = JSON.parse(text); } catch (_err) { data = null; }
    }
    if (!response.ok) {
      const error = new Error((data && data.error) || `HTTP ${response.status}`);
      error.status = response.status;
      error.data = data;
      throw error;
    }
    return data;
  }
  function showToast(message, isError = false) {
    if (!els.toast) return;
    els.toast.textContent = message;
    els.toast.classList.toggle('error', isError);
    els.toast.classList.remove('hidden');
    window.clearTimeout(state.toastTimer);
    state.toastTimer = window.setTimeout(() => els.toast.classList.add('hidden'), isError ? 5200 : 3200);
  }

  // ------------------------------------------------------------------ boot
  function cacheEls() {
    [
      'loadingScreen', 'workspace', 'recordingSelect', 'verdictPill', 'jobMini', 'jobMiniText', 'btnRefresh', 'btnRun',
      'toast', 'vgaCanvas', 'vgaBlank', 'vgaBlankText', 'hudMode', 'hudFormat', 'hudFrame', 'hudTime', 'hudCycle',
      'modePill', 'nowSecond', 'nowSecondLabel', 'nowCycle', 'nowRange', 'nowFrame', 'totalDuration', 'totalCycles',
      'stateCycleTag', 'stateBody', 'tlCps', 'tlLabels', 'tlTrack', 'tlCells', 'tlMarkers', 'tlPlayhead', 'tlBubble',
      'tlCaption', 'btnPlay', 'btnPrevSec', 'btnNextSec', 'speedGroup', 'transportInfo', 'filmstripInfo', 'filmstrip',
      'eventsCount', 'uartCount', 'tabHint', 'tab-overview', 'tab-events', 'tab-uart', 'tab-log', 'eventsList',
      'uartCursorInfo', 'uartText', 'uartLines', 'simLog', 'outputDurationTag', 'posterImg', 'posterBadge', 'posterCaption',
      'dlMp4', 'dlGif', 'dlPoster', 'dlLog', 'specList', 'runInfoVerdict', 'runInfoTitle', 'runInfoSubtitle',
      'runInfoList', 'plusargsWrap', 'warningBox', 'runDescription', 'footerToolchain', 'runModal', 'btnCloseModal',
      'runFormWrap', 'runForm', 'presetSelect', 'nameInput', 'tbInput', 'tbSuggestions', 'topInput', 'cpsInput',
      'fpsInput', 'presetInfo', 'btnAddPlusarg', 'plusargsList', 'formError', 'btnCancelRun', 'btnSubmitRun',
      'runProgress', 'progressTitle', 'progressSub', 'progressElapsed', 'progressStages', 'progressError',
      'progressJobId', 'jobLog', 'progressResult', 'btnBackToForm', 'btnBackground', 'btnRunAgain', 'btnOpenResult',
    ].forEach((id) => { els[id.replace(/-/g, '_')] = $(id); });
  }

  function parseHashParams() {
    const source = window.location.hash ? window.location.hash.slice(1) : window.location.search.slice(1);
    return new URLSearchParams(source || '');
  }

  function applyState(data) {
    state.recordings = Array.isArray(data.recordings) ? data.recordings : [];
    state.testbenches = Array.isArray(data.testbenches) ? data.testbenches : [];
    state.toolchain = data.toolchain || {};
    state.server = data.server || {};
    populateRecordingSelect();
    populateTbSuggestions();
    updateToolchainFooter();
  }

  function updateToolchainFooter() {
    if (!els.footerToolchain) return;
    const toolchain = state.toolchain || {};
    const verilator = toolchain.verilator || (toolchain.error ? 'Verilator 未就绪' : 'Verilator');
    const mode = toolchain.mode === 'wsl' ? 'WSL' : '本机';
    els.footerToolchain.textContent = `${verilator} · ${mode}${toolchain.ok ? '' : ' · 不可用'}`;
  }

  function populateRecordingSelect() {
    if (!els.recordingSelect) return;
    if (!state.recordings.length) {
      els.recordingSelect.innerHTML = '<option value="">暂无录像</option>';
      return;
    }
    els.recordingSelect.innerHTML = state.recordings.map((rec) => {
      const label = `${rec.title} · ${durationShort(rec.duration_seconds)} s · ${rec.verdict}`;
      return `<option value="${esc(rec.id)}">${esc(label)}</option>`;
    }).join('');
    const selectable = state.recordings.some((rec) => rec.id === state.recId);
    if (selectable) els.recordingSelect.value = state.recId;
  }

  function populateTbSuggestions() {
    if (!els.tbSuggestions) return;
    const paths = new Set();
    state.testbenches.forEach((entry) => { if (entry.tb) paths.add(entry.tb); });
    state.recordings.forEach((rec) => { if (rec.tb) paths.add(rec.tb); });
    els.tbSuggestions.innerHTML = Array.from(paths).map((path) => `<option value="${esc(path)}"></option>`).join('');
  }

  function showFatal(error) {
    if (!els.loadingScreen) return;
    els.loadingScreen.classList.remove('hidden');
    els.loadingScreen.innerHTML = `
      <div class="loading-card">
        <div class="vga-blank-icon" style="margin-bottom:8px">CONNECTION ERROR</div>
        <div class="loading-title">无法连接 Emulator 后端</div>
        <div class="loading-sub" style="max-width:520px; white-space:pre-wrap">${esc(error && error.message ? error.message : String(error))}</div>
        <div style="margin-top:14px"><button class="btn btn-primary" type="button" onclick="location.reload()">重新加载</button></div>
      </div>`;
  }

  function showEmptyState() {
    els.workspace.classList.add('hidden');
    els.loadingScreen.classList.remove('hidden');
    els.loadingScreen.innerHTML = `
      <div class="loading-card empty-card">
        <div class="eyebrow">NO RECORDINGS YET</div>
        <div class="loading-title" style="margin-top:8px; font-size:18px">还没有仿真录像</div>
        <div class="loading-sub" style="max-width:460px; margin:8px auto 16px; line-height:1.7">
          选择内置测试台（SeaBIOS POST 或 VGA 动态测试卡），或输入任意已接入 emu_trace_pkg / emu_vga_recorder 的 testbench 路径，运行后会自动生成 VGA 录像与秒级时间轴。
        </div>
        <button id="btnEmptyRun" class="btn btn-primary btn-wide" type="button">运行第一个 Testbench</button>
      </div>`;
    const btn = $('btnEmptyRun');
    if (btn) btn.addEventListener('click', () => openFormModal(true));
  }

  async function boot() {
    cacheEls();
    bindEvents();
    try {
      const data = await api('/api/state');
      applyState(data);
      populatePresets();
      if (data.active_job) resumeJob(data.active_job);
      if (!state.recordings.length) {
        showEmptyState();
        return;
      }
      const params = parseHashParams();
      const wanted = params.get('rec') || storeGet('emulator.lastRec') || 'seabios_post';
      const rec = state.recordings.find((item) => item.id === wanted)
        || state.recordings.find((item) => item.id === 'seabios_post')
        || state.recordings[0];
      const options = {};
      const cycleParam = params.get('cycle');
      const secParam = params.get('sec');
      if (cycleParam !== null && cycleParam !== '' && Number.isFinite(Number(cycleParam))) options.cycle = Number(cycleParam);
      else if (secParam !== null && secParam !== '' && Number.isFinite(Number(secParam))) options.second = Number(secParam);
      if (params.get('tab')) options.tab = params.get('tab');
      await selectRecording(rec.id, options);
      state.booted = true;
    } catch (error) {
      showFatal(error);
    }
  }

  // ------------------------------------------------------------------ recording selection
  async function selectRecording(recId, options = {}) {
    pausePlayback();
    const manifest = await api(`/api/recordings/${encodeURIComponent(recId)}`);
    state.manifest = manifest;
    state.recId = manifest.id;
    if (!state.runningJobId) els.jobMini.classList.add('hidden');
    state.manifestCache.set(manifest.id, manifest);
    els.loadingScreen.classList.add('hidden');
    els.workspace.classList.remove('hidden');
    storeSet('emulator.lastRec', manifest.id);
    if (state.recordings.some((rec) => rec.id === manifest.id)) els.recordingSelect.value = manifest.id;
    state.imageCache.clear();
    state.activeFrame = null;
    state.activeFrameSrc = '';
    state.activeState = null;
    state.activeStateKey = '';
    state.lastUartKey = '';
    state.lastSlow = 0;
    state.logLoadedFor = null;
    state.bands = [];
    state.activeTab = options.tab || 'overview';
    els.simLog.textContent = '选择“仿真日志”标签后加载 sim.log ...';

    renderRecordingMeta();
    buildTimeline();
    buildFilmstrip();
    renderOverviewStatic();
    renderEventsStatic();
    renderSidePanels();
    els.loadingScreen.classList.add('hidden');

    const timebase = manifest.timebase;
    let initialCycle = timebase.total_cycles;
    if (Number.isFinite(options.cycle)) initialCycle = options.cycle;
    else if (Number.isFinite(options.second)) initialCycle = options.second * timebase.cycles_per_second;
    state.currentCycle = clamp(initialCycle, 0, timebase.total_cycles);
    state.playing = false;
    updatePlayUi();
    activateTab(state.activeTab, { silent: true });
    renderMoment(true);
    updateHash();
    preloadFrames();
  }

  function preloadFrames() {
    const manifest = state.manifest;
    if (!manifest) return;
    manifest.frames.filter((frame) => frame.changed).forEach((frame) => {
      getImage(recordingUrlFor(state.recId, frame.image));
    });
  }

  function renderRecordingMeta() {
    const manifest = state.manifest;
    const verdict = manifest.run.verdict || 'UNKNOWN';
    els.verdictPill.textContent = verdict;
    els.verdictPill.className = `pill ${verdict === 'PASS' ? 'pill-pass' : 'pill-fail'}`;
    els.runInfoVerdict.textContent = verdict;
    els.runInfoVerdict.className = `pill ${verdict === 'PASS' ? 'pill-pass' : 'pill-fail'}`;
    const hw = manifest.hardware;
    els.hudMode.textContent = `VGA ${hw.width}×${hw.height}`;
    els.hudFormat.textContent = String(hw.pixel_format || 'rgb444').toUpperCase();
    els.outputDurationTag.textContent = `${fmtNumber(manifest.timebase.duration_seconds, 2)} s`;
  }

  // ------------------------------------------------------------------ timeline static
  function pickLabelStep(maxSecond) {
    if (maxSecond <= 16) return 1;
    const targets = [2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200, 14400, 43200];
    for (const step of targets) {
      if (maxSecond / step <= 12) return step;
    }
    const raw = maxSecond / 10;
    const power = Math.pow(10, Math.floor(Math.log10(raw)));
    for (const factor of [1, 2, 5, 10]) {
      if (power * factor >= raw) return power * factor;
    }
    return power * 10;
  }

  function buildTimeline() {
    const manifest = state.manifest;
    const tb = manifest.timebase;
    const cps = tb.cycles_per_second;
    const total = tb.total_cycles;
    const duration = tb.duration_seconds;
    const maxSecond = tb.max_second;

    els.tlCps.textContent = fmt(cps);
    els.tlTrack.setAttribute('aria-valuemin', '0');
    els.tlTrack.setAttribute('aria-valuemax', String(maxSecond));
    els.tlTrack.setAttribute('aria-valuenow', '0');

    const step = pickLabelStep(maxSecond);
    const labeled = new Set();
    const labelHtml = [];
    const makeLabel = (second) => {
      const ratio = duration > 0 ? second / duration : 0;
      const cls = ratio <= 0.0001 ? 'edge-left' : (ratio >= 0.93 ? 'edge-right' : '');
      return `<span class="tl-label ${cls}" data-second="${second}" style="left:${(ratio * 100).toFixed(4)}%" title="第 ${second} 秒 · cycle ${fmt(second * cps)}">${second}s</span>`;
    };
    for (let second = 0; second <= maxSecond; second += step) {
      labeled.add(second);
      labelHtml.push(makeLabel(second));
    }
    if (!labeled.has(maxSecond)) {
      const previous = Math.max(...Array.from(labeled));
      if ((maxSecond - previous) / Math.max(duration, 0.0001) > 0.035) labelHtml.push(makeLabel(maxSecond));
    }
    els.tlLabels.innerHTML = labelHtml.join('');

    const bands = [];
    for (let second = 0; second <= maxSecond; second++) {
      const span = Math.min(1, duration - second);
      if (span > 1e-6) bands.push({ second, span });
    }
    state.bands = bands;
    els.tlCells.innerHTML = bands.map((band, index) => {
      const width = band.span / duration * 100;
      const lowText = bands.length <= 14 ? `cycle ${fmt(band.second * cps)}` : `${band.second} s`;
      return `<div class="tl-cell" data-second="${band.second}" data-band="${index}" style="width:${width.toFixed(5)}%"><span class="cell-lo">${esc(lowText)}</span></div>`;
    }).join('');

    const markers = manifest.events.filter((event) => ['system', 'milestone', 'checkpoint', 'frame', 'vga_frame'].includes(event.kind));
    els.tlMarkers.innerHTML = markers.map((event) => {
      const left = total > 0 ? clamp(event.cycle / total, 0, 1) * 100 : 0;
      const title = `${event.title} · 第 ${event.second} 秒 · cycle ${fmt(event.cycle)}`;
      return `<button type="button" class="tl-marker" data-kind="${esc(event.kind)}" data-index="${event.index}" data-cycle="${event.cycle}" style="left:${left.toFixed(4)}%" title="${esc(title)}" aria-label="${esc(title)}"></button>`;
    }).join('');

    els.tlCaption.textContent = `整秒刻度 0..${maxSecond}；第 N 秒对应 cycle = N × ${fmt(cps)}。拖动或点击时吸附最近的整秒，点击标记可定位到精确 cycle。`;
  }

  function buildFilmstrip() {
    const manifest = state.manifest;
    const tb = manifest.timebase;
    const changed = manifest.frames.filter((frame) => frame.changed);
    els.filmstripInfo.textContent = `${changed.length} 个唯一画面 · 共 ${manifest.frames.length} 帧完成 · 点击缩略图定位`;
    if (!changed.length) {
      els.filmstrip.innerHTML = '<div class="filmstrip-empty">本次仿真没有捕获到 VGA 画面。</div>';
      return;
    }
    els.filmstrip.innerHTML = changed.map((frame) => {
      const seconds = frame.start_cycle / tb.cycles_per_second;
      const sec = Math.min(tb.max_second, Math.max(0, Math.floor(seconds + 1e-9)));
      const title = `帧 ${frame.no} · 画面自 cycle ${fmt(frame.start_cycle)} 起生效（完成于 cycle ${fmt(frame.cycle)}）`;
      return `<button type="button" class="thumb" data-image="${esc(frame.image)}" data-cycle="${frame.start_cycle}" title="${esc(title)}">
        <img src="${recordingUrl(frame.image)}" alt="VGA 帧 ${frame.no}" loading="lazy">
        <div class="thumb-meta"><span class="thumb-sec">第 ${sec} 秒</span><span class="thumb-no">T+${seconds.toFixed(2)}s</span></div>
        <div class="thumb-cyc">cycle ${fmt(frame.start_cycle)}</div>
      </button>`;
    }).join('');
  }

  // ------------------------------------------------------------------ overview / events / side panels
  function renderOverviewStatic() {
    const manifest = state.manifest;
    const run = manifest.run;
    const tb = manifest.timebase;
    const stats = manifest.stats;
    const warnings = manifest.warnings || [];
    const warnHtml = warnings.length
      ? `<div class="warn-inline"><span>!</span><div><b>仿真/时序告警</b><br>${warnings.map((warning) => esc(warning)).join('<br>')}</div></div>`
      : '';
    const simTime = run.sim_wall_seconds !== null && run.sim_wall_seconds !== undefined
      ? `${fmtNumber(run.sim_wall_seconds, 2)} s${run.sim_speed_ms_per_s ? ` · ${fmtNumber(run.sim_speed_ms_per_s, 2)} ms/s` : ''}`
      : '—';
    const summaryRows = [
      ['判定结果', `<span class="pill ${run.verdict === 'PASS' ? 'pill-pass' : 'pill-fail'}">${esc(run.verdict || 'UNKNOWN')}</span>`],
      ['PASS 行', `<span class="mono">${esc(run.pass_line || '—')}</span>`],
      ['Testbench', `<span class="mono">${esc(manifest.testbench.tb || '—')}</span>`],
      ['Top Module', `<span class="mono">${esc(manifest.testbench.top || '—')}</span>`],
      ['仿真总周期', `<span class="mono">${fmt(tb.total_cycles)}</span>`],
      ['仿真耗时', `<span class="mono">${esc(simTime)}</span>`],
      ['时间基准', `<span class="mono">1 s = ${fmt(tb.cycles_per_second)} cycles</span>`],
      ['VGA 捕获', `${stats.frames_completed} 帧完成 / ${stats.frames_changed} 个唯一画面`],
      ['录制生成时间', `<span class="mono">${esc(formatDateTime(manifest.created_at))}</span>`],
    ];
    const summaryHtml = summaryRows.map(([key, value]) => `<dt>${esc(key)}</dt><dd>${value}</dd>`).join('');

    let milestones = manifest.events.filter((event) => ['system', 'milestone', 'checkpoint'].includes(event.kind));
    if (milestones.length < 3) {
      milestones = manifest.events.filter((event) => ['system', 'milestone', 'checkpoint', 'frame'].includes(event.kind));
    }
    const milestoneHtml = milestones.length
      ? `<ol class="milestones">${milestones.map((event) => `
          <li class="milestone-item" data-cycle="${event.cycle}" data-index="${event.index}" title="${esc(event.detail || event.title)}">
            <span class="ms-dot"></span>
            <span class="ms-title">${esc(event.title)}<small>${esc(event.detail || '')}</small></span>
            <span class="ms-when">第 ${event.second} 秒<b>${fmt(event.cycle)}</b></span>
          </li>`).join('')}</ol>`
      : '<div class="state-empty">本次 trace 没有里程碑事件。</div>';

    const frameRows = manifest.frames.map((frame) => {
      const startSec = Math.min(tb.max_second, Math.max(0, Math.floor(frame.start_cycle / tb.cycles_per_second + 1e-9)));
      return `<tr data-cycle="${frame.start_cycle}" title="点击定位到该画面开始生效的 cycle">
        <td class="mono">#${String(frame.no).padStart(2, '0')}</td>
        <td class="mono">${fmt(frame.start_cycle)}</td>
        <td class="mono">${fmt(frame.cycle)}</td>
        <td>第 ${startSec} 秒</td>
        <td><span class="status-chip ${frame.changed ? 'changed' : 'same'}">${frame.changed ? '新画面' : '沿用'}</span></td>
        <td class="mono">${frame.hsync_falls} / ${frame.vsync_falls}</td>
        <td class="mono">${esc(frame.image.split('/').pop())}</td>
      </tr>`;
    }).join('');
    const tableHtml = manifest.frames.length
      ? `<div class="ov-table-wrap"><table class="ov-table">
          <thead><tr><th>帧</th><th>生效 cycle</th><th>完成 cycle</th><th>所在整秒</th><th>画面</th><th>HSYNC / VSYNC</th><th>图像</th></tr></thead>
          <tbody>${frameRows}</tbody>
        </table></div>`
      : '<div class="state-empty">没有 VGA 帧。</div>';

    els.tab_overview.innerHTML = `
      ${warnHtml}
      <div class="ov-card">
        <div class="ov-title"><span>执行摘要</span><small>EXECUTION</small></div>
        <dl class="kv-grid">${summaryHtml}</dl>
      </div>
      <div class="ov-card">
        <div class="ov-title"><span>关键里程碑</span><small>${milestones.length} EVENTS · 点击定位</small></div>
        ${milestoneHtml}
      </div>
      <div class="ov-card wide">
        <div class="ov-title"><span>VGA 帧列表</span><small>${manifest.frames.length} FRAMES · 点击行定位</small></div>
        ${tableHtml}
      </div>`;
  }

  function renderEventsStatic() {
    const manifest = state.manifest;
    const events = manifest.events;
    els.eventsCount.textContent = String(events.length);
    els.uartCount.textContent = String(manifest.uart.total_chars);
    if (!events.length) {
      els.eventsList.innerHTML = '<div class="state-empty">本次 trace 没有事件。</div>';
      return;
    }
    els.eventsList.innerHTML = events.map((event) => {
      const badgeClass = KIND_CLASSES[event.kind] || 'eb-note';
      const badgeLabel = KIND_LABELS[event.kind] || String(event.kind || 'note').toUpperCase();
      return `<button type="button" class="event-row" data-index="${event.index}" data-cycle="${event.cycle}" data-second="${event.second}">
        <span class="event-when"><span class="event-sec">第 ${event.second} 秒</span><span class="event-cyc">cycle ${fmt(event.cycle)}</span></span>
        <span class="event-badge ${badgeClass}">${esc(badgeLabel)}</span>
        <span class="event-main"><span class="event-title">${esc(event.title)}</span><span class="event-detail">${esc(event.detail || '')}</span></span>
        <span class="event-arrow">›</span>
      </button>`;
    }).join('');
  }

  function setDownloadLink(element, recId, rel, filename) {
    if (rel) {
      element.href = recordingUrlFor(recId, rel);
      element.setAttribute('download', filename);
      element.classList.remove('disabled');
      element.removeAttribute('aria-disabled');
    } else {
      element.href = '#';
      element.removeAttribute('download');
      element.classList.add('disabled');
      element.setAttribute('aria-disabled', 'true');
    }
  }

  function specRow(label, value) {
    return `<dt>${esc(label)}</dt><dd>${value}</dd>`;
  }

  function renderSidePanels() {
    const manifest = state.manifest;
    const recId = manifest.id;
    const tb = manifest.timebase;
    const hw = manifest.hardware;
    const outputs = manifest.outputs || {};
    const stats = manifest.stats;
    const run = manifest.run;

    const posterRel = outputs.poster || manifest.frames[manifest.frames.length - 1].image;
    els.posterImg.src = recordingUrl(posterRel);
    els.posterBadge.textContent = `${hw.width} × ${hw.height}`;
    const posterFrame = manifest.frames[manifest.frames.length - 1];
    els.posterCaption.textContent = `POSTER · FRAME ${String(posterFrame.no).padStart(2, '0')}`;
    setDownloadLink(els.dlMp4, recId, outputs.mp4, `${recId}_vga.mp4`);
    setDownloadLink(els.dlGif, recId, outputs.gif, `${recId}_preview.gif`);
    setDownloadLink(els.dlPoster, recId, outputs.poster || posterRel, `${recId}_poster.png`);
    setDownloadLink(els.dlLog, recId, outputs.sim_log, `${recId}_sim.log`);

    const videoInfo = outputs.mp4 ? `${manifest.playback.video_fps} fps · MP4V` : '未生成';
    const specRows = [
      ['录制时长', `${fmtNumber(tb.duration_seconds, 3)} s <span class="mono">(整秒 0..${tb.max_second})</span>`],
      ['时间基准', `<span class="mono">1 s = ${fmt(tb.cycles_per_second)} cycles</span>`],
      ['仿真周期', `<span class="mono">${fmt(tb.total_cycles)}</span>`],
      ['CPU 时钟', `<span class="mono">${esc(formatHz(hw.clock_hz))}</span>`],
      ['VGA 帧周期', `<span class="mono">${fmt(hw.frame_period_cycles)} cycles</span>`],
      ['仿真帧率', `<span class="mono">${fmtNumber(hw.frame_rate_hz, 2)} fps</span>`],
      ['VGA 捕获', `${stats.frames_completed} 帧 / ${stats.frames_changed} 唯一画面`],
      ['MP4 录像', `<span class="mono">${esc(videoInfo)}</span>`],
      ['录像体积', `<span class="mono">${esc(formatBytes(stats.recorded_bytes))}</span>`],
    ];
    els.specList.innerHTML = specRows.map(([label, value]) => specRow(label, value)).join('');

    els.runInfoTitle.textContent = manifest.title || manifest.id;
    els.runInfoSubtitle.textContent = manifest.subtitle || manifest.testbench.tb || '';
    const simTime = run.sim_wall_seconds !== null && run.sim_wall_seconds !== undefined
      ? `${fmtNumber(run.sim_wall_seconds, 2)} s${run.sim_speed_ms_per_s ? ` · ${fmtNumber(run.sim_speed_ms_per_s, 2)} ms/s` : ''}`
      : '—';
    const infoRows = [
      ['Testbench', `<span class="mono">${esc(manifest.testbench.tb || '—')}</span>`],
      ['Top Module', `<span class="mono">${esc(manifest.testbench.top || '—')}</span>`],
      ['判定', `<span class="pill ${run.verdict === 'PASS' ? 'pill-pass' : 'pill-fail'}" style="height:20px">${esc(run.verdict || 'UNKNOWN')}</span>`],
      ['仿真耗时', `<span class="mono">${esc(simTime)}</span>`],
      ['录像生成', `<span class="mono">${esc(formatDateTime(manifest.created_at))}</span>`],
      ['测试台预设', `<span class="mono">${esc(manifest.testbench.preset_id || '自定义')}</span>`],
      ['录像帧率', `<span class="mono">${manifest.playback.video_fps} fps</span>`],
    ];
    els.runInfoList.innerHTML = infoRows.map(([label, value]) => specRow(label, value)).join('');

    const plusargs = manifest.testbench.plusargs || {};
    const plusKeys = Object.keys(plusargs);
    els.plusargsWrap.innerHTML = plusKeys.length
      ? plusKeys.map((key) => `<span class="plusarg-chip">+${esc(key)}=${esc(plusargs[key])}</span>`).join('')
      : '<span class="plusarg-chip">无额外 plusargs</span>';

    const warnings = manifest.warnings || [];
    if (warnings.length) {
      els.warningBox.innerHTML = `<b>注意 · ${warnings.length} 条告警</b>${warnings.map((warning) => `<div>· ${esc(warning)}</div>`).join('')}`;
      els.warningBox.classList.remove('hidden');
    } else {
      els.warningBox.classList.add('hidden');
    }
    els.runDescription.textContent = manifest.description || `由 ${manifest.testbench.tb || 'testbench'} 生成的仿真录像。`;
  }

  // ------------------------------------------------------------------ frame rendering
  function selectFrame(cycle) {
    const frames = state.manifest.frames;
    const found = latestByCycle(frames, cycle, 'start_cycle');
    return found || frames[0];
  }

  function getImage(src) {
    let image = state.imageCache.get(src);
    if (!image) {
      image = new Image();
      image.decoding = 'async';
      image.onload = () => { if (state.activeFrameSrc === src) drawFrame(); };
      image.onerror = () => {
        if (state.activeFrameSrc === src) {
          els.vgaBlankText.textContent = 'VGA 帧图像加载失败';
          els.vgaBlank.classList.remove('hidden');
        }
      };
      image.src = src;
      state.imageCache.set(src, image);
    }
    return image;
  }

  function drawFrame() {
    const canvas = els.vgaCanvas;
    const ctx = canvas.getContext('2d');
    ctx.imageSmoothingEnabled = false;
    ctx.fillStyle = '#020304';
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    const frame = state.activeFrame;
    if (!frame) {
      els.vgaBlankText.textContent = '当前时刻尚无完整 VGA 帧';
      els.vgaBlank.classList.remove('hidden');
      return;
    }
    const image = getImage(state.activeFrameSrc);
    if (image.complete && image.naturalWidth > 0) {
      ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
      els.vgaBlank.classList.add('hidden');
    } else if (image.complete && image.naturalWidth === 0) {
      els.vgaBlankText.textContent = 'VGA 帧图像加载失败';
      els.vgaBlank.classList.remove('hidden');
    } else {
      els.vgaBlankText.textContent = '正在加载 VGA 帧 ...';
      els.vgaBlank.classList.remove('hidden');
    }
  }

  function updateFrameUi() {
    const frame = state.activeFrame;
    Array.from(els.filmstrip.querySelectorAll('.thumb')).forEach((thumb) => {
      thumb.classList.toggle('active', Boolean(frame) && thumb.dataset.image === frame.image);
    });
    if (!frame) {
      els.hudFrame.textContent = 'FRAME —';
      els.nowFrame.textContent = '当前画面：尚无完整帧';
      state.activeFrameSrc = '';
      drawFrame();
      return;
    }
    els.hudFrame.textContent = `FRAME ${String(frame.no).padStart(2, '0')} · ${frame.changed ? '新画面' : '沿用画面'}`;
    els.nowFrame.textContent = `当前画面：帧 ${frame.no} · 完整于 cycle ${fmt(frame.cycle)}（${frame.changed ? '新画面' : '沿用上一画面'}）`;
    const src = recordingUrl(frame.image);
    if (state.activeFrameSrc !== src) {
      state.activeFrameSrc = src;
      drawFrame();
    }
  }

  // ------------------------------------------------------------------ inspector / UART / highlights
  function secondDisplayInfo(cycle) {
    const tb = state.manifest.timebase;
    const cps = tb.cycles_per_second;
    const total = tb.total_cycles;
    const clamped = clamp(cycle, 0, total);
    const sec = Math.min(tb.max_second, Math.floor(clamped / cps));
    const start = sec * cps;
    if (start >= total) return { sec, start: total, end: total, boundary: true };
    const end = Math.min(total, start + cps - 1);
    return { sec, start, end, boundary: false };
  }

  function reasonText(reason) {
    return REASON_LABELS[reason] || (reason ? `采样：${reason}` : '');
  }

  function renderState() {
    const st = state.activeState;
    if (!st) {
      els.stateCycleTag.textContent = '@ —';
      els.stateBody.innerHTML = '<div class="state-empty">当前时刻尚无状态快照。</div>';
      return;
    }
    const fields = st.fields;
    els.stateCycleTag.textContent = `@ cycle ${fmt(st.cycle)}`;
    const reason = reasonText(fields.reason);
    if (fields.eax !== undefined) {
      const cpText = String(fields.checkpoint || 'CP0');
      const cp = Number(cpText.replace(/[^0-9]/g, '')) || 0;
      const steps = [0, 1, 2, 3].map((index) => `<i class="${index < cp ? 'on' : ''}"></i>`).join('');
      const registers = [['EAX', 'eax'], ['EBX', 'ebx'], ['ECX', 'ecx'], ['EDX', 'edx'], ['ESP', 'esp'], ['EBP', 'ebp'], ['ESI', 'esi'], ['EDI', 'edi']];
      const mode = fields.mode || (fields.pe === '1' ? 'Protected mode' : 'Real mode');
      const modeClass = fields.pe === '0' || /real/i.test(mode) ? 'real' : '';
      els.stateBody.innerHTML = `
        <div class="state-top">
          <span class="mode-chip ${modeClass}">${esc(mode)}</span>
          <span class="cp-chip">${esc(txt(fields.checkpoint))}</span>
        </div>
        <div class="pc-line"><span class="pc-label">CS:EIP</span><span class="pc-value">${esc(txt(fields.pc))}</span></div>
        <div class="cp-track" title="POST 检查点进度">${steps}</div>
        <div class="reg-grid">
          ${registers.map(([label, key]) => `<div class="reg-cell"><div class="reg-name">${label}</div><div class="reg-val">${esc(txt(fields[key]))}</div></div>`).join('')}
        </div>
        <div class="mini-kv">
          <div><span class="k">EFLAGS</span><span class="v">${esc(txt(fields.eflags))}</span></div>
          <div><span class="k">CR0</span><span class="v">${esc(txt(fields.cr0))}</span></div>
          <div><span class="k">POST 阶段</span><span class="v">${esc(txt(fields.post_stage))}</span></div>
          <div><span class="k">UART 字节</span><span class="v">${esc(txt(fields.uart_chars))}</span></div>
          <div><span class="k">完整帧</span><span class="v">${esc(txt(fields.vga_frames))}</span></div>
          <div><span class="k">已存画面</span><span class="v">${esc(txt(fields.vga_saved_frames))}</span></div>
        </div>
        <div class="state-foot"><span>${esc(reason)}</span><span id="stateDelta"></span></div>`;
    } else {
      const skip = new Set(['reason', 'uart_text']);
      const rows = Object.entries(fields)
        .filter(([key]) => !skip.has(key))
        .map(([key, value]) => `<div><span class="k">${esc(FIELD_LABELS[key] || key)}</span><span class="v">${esc(txt(value))}</span></div>`)
        .join('');
      els.stateBody.innerHTML = `
        <div class="generic-kv">${rows || '<div class="state-empty">快照为空</div>'}</div>
        <div class="state-foot"><span>${esc(reason)}</span><span id="stateDelta"></span></div>`;
    }
  }

  function updateStateDelta() {
    const st = state.activeState;
    const deltaEl = $('stateDelta');
    if (!st || !deltaEl) return;
    const delta = Math.max(0, Math.round(state.currentCycle) - st.cycle);
    deltaEl.textContent = delta > 0 ? `晚于快照 ${fmt(delta)} cycles` : '快照即当前周期';
  }

  function updateUart(cycle) {
    const manifest = state.manifest;
    const uart = manifest.uart || { chunks: [], lines: [], total_chars: 0 };
    const inputEvents = (manifest.io_events || []).filter((event) => event.kind === 'uart_rx' && event.cycle <= cycle);
    const inputStatus = document.getElementById('uartInputStatus');
    if (inputStatus) inputStatus.textContent = inputEvents.length
      ? `UART 输入：${inputEvents.map((event) => `0x${event.byte.toString(16).padStart(2, '0')}`).join(' ')}`
      : 'UART 输入：无';
    if (!uart.total_chars) {
      if (state.lastUartKey !== `${state.recId}|empty`) {
        state.lastUartKey = `${state.recId}|empty`;
        els.uartText.innerHTML = '<span class="uart-empty">该 testbench 没有输出 UART 数据。可查看“概览”和“事件时间线”中的寄存器与 VGA 信息。</span>';
        els.uartLines.innerHTML = '<div class="uart-lines-empty">没有 UART 行记录</div>';
        els.uartCursorInfo.textContent = '0 / 0 chars';
      }
      return;
    }
    let text = '';
    let visibleLines = 0;
    for (const chunk of uart.chunks) {
      if (chunk.cycle <= cycle) text += chunk.text;
    }
    for (const line of uart.lines) {
      if (line.cycle <= cycle) visibleLines += 1;
    }
    const key = `${state.recId}|${text.length}|${visibleLines}`;
    if (key === state.lastUartKey) return;
    state.lastUartKey = key;
    if (text) {
      els.uartText.innerHTML = `${esc(text)}<span class="uart-cursor"></span>`;
    } else {
      els.uartText.innerHTML = '<span class="uart-empty">当前回放时刻尚未收到 UART 字节 ...</span><span class="uart-cursor"></span>';
    }
    els.uartText.scrollTop = els.uartText.scrollHeight;
    els.uartCursorInfo.textContent = `${text.length} / ${uart.total_chars} chars · 行 ${visibleLines}/${uart.lines.length}`;
    els.uartLines.innerHTML = uart.lines.map((line, index) => {
      const visible = line.cycle <= cycle;
      const latest = visible && index === visibleLines - 1;
      return `<div class="uart-line ${visible ? '' : 'future'} ${latest ? 'latest' : ''}" data-cycle="${line.cycle}" title="点击定位 · 行在 cycle ${fmt(line.cycle)} 完成">
        <div><span class="ln">L${String(index + 1).padStart(2, '0')}</span><span class="lc">${fmt(line.cycle)} cyc</span></div>
        <div class="lt">${esc(line.text || ' ')}</div>
      </div>`;
    }).join('');
  }

  function highlightTimeDependent(cycle, second) {
    const events = state.manifest.events;
    const current = latestByCycle(events, cycle);
    const currentIndex = current ? current.index : -1;
    Array.from(els.eventsList.children).forEach((row) => {
      const rowSecond = Number(row.dataset.second);
      const rowIndex = Number(row.dataset.index);
      row.classList.toggle('in-second', rowSecond === second);
      row.classList.toggle('current', rowIndex === currentIndex);
    });
    const milestones = Array.from(els.tab_overview.querySelectorAll('.milestone-item'));
    let lastReached = -1;
    milestones.forEach((item, index) => {
      if (Number(item.dataset.cycle) <= Math.round(cycle) && Number(item.dataset.cycle) <= cycle + 0.5) lastReached = index;
    });
    milestones.forEach((item, index) => {
      item.classList.toggle('reached', index <= lastReached);
      item.classList.toggle('current', index === lastReached);
    });
  }

  function renderSlowPanels() {
    const manifest = state.manifest;
    if (!manifest) return;
    const tb = manifest.timebase;
    const cps = tb.cycles_per_second;
    const total = tb.total_cycles;
    const cycle = clamp(state.currentCycle, 0, total);
    const rounded = Math.round(cycle);
    const info = secondDisplayInfo(cycle);

    els.nowSecond.textContent = String(info.sec);
    els.nowSecondLabel.textContent = `第 ${info.sec} 秒`;
    els.nowCycle.textContent = fmt(rounded);
    if (info.boundary) {
      els.nowRange.textContent = `结束边界 · cycle ${fmt(total)}（时间轴末端）`;
    } else if (info.start === info.end) {
      els.nowRange.textContent = `本秒范围 cycle ${fmt(info.start)}`;
    } else {
      els.nowRange.textContent = `本秒范围 ${fmt(info.start)} – ${fmt(info.end)} cycle`;
    }
    els.totalDuration.textContent = `${fmtNumber(tb.duration_seconds, 3)} s`;
    els.totalCycles.textContent = fmt(total);
    els.transportInfo.textContent = `第 ${info.sec} 秒 / 整秒 0..${tb.max_second} · ${fmtNumber(tb.duration_seconds, 2)} s`;
    els.hudTime.textContent = `T+ ${(cycle / cps).toFixed(3)} s`;
    els.hudCycle.textContent = `cycle ${fmt(rounded)}`;

    if (state.playing) {
      els.modePill.textContent = 'PLAYING';
      els.modePill.className = 'pill pill-live';
    } else {
      els.modePill.textContent = 'PAUSED';
      els.modePill.className = 'pill pill-quiet';
    }

    const bandSecond = Math.min(tb.max_second, Math.floor(Math.min(cycle, total - 1e-6) / cps));
    Array.from(els.tlCells.children).forEach((cell) => {
      cell.classList.toggle('active', Number(cell.dataset.second) === bandSecond);
    });

    const st = latestByCycle(manifest.states, cycle);
    const stateKey = st ? `${state.recId}|${st.cycle}|${Object.keys(st.fields).length}` : `${state.recId}|none`;
    if (stateKey !== state.activeStateKey) {
      state.activeStateKey = stateKey;
      state.activeState = st;
      renderState();
    }
    updateStateDelta();
    updateUart(cycle);
    highlightTimeDependent(cycle, info.sec);
  }

  // ------------------------------------------------------------------ playback / scrubbing
  function updatePlayhead() {
    const manifest = state.manifest;
    if (!manifest) return;
    const tb = manifest.timebase;
    const total = tb.total_cycles;
    const cps = tb.cycles_per_second;
    const cycle = clamp(state.currentCycle, 0, total);
    const ratio = total > 0 ? cycle / total : 0;
    els.tlPlayhead.style.left = `${(ratio * 100).toFixed(4)}%`;
    els.tlPlayhead.classList.toggle('edge-left', ratio < 0.085);
    els.tlPlayhead.classList.toggle('edge-right', ratio > 0.915);
    const sec = Math.min(tb.max_second, Math.floor(cycle / cps));
    const rounded = Math.round(cycle);
    els.tlBubble.textContent = `第 ${sec} 秒 · cycle ${fmt(rounded)}`;
    els.tlTrack.setAttribute('aria-valuenow', String(sec));
    els.tlTrack.setAttribute('aria-valuetext', `第 ${sec} 秒，cycle ${rounded}`);
  }

  function renderMoment(force = false) {
    const manifest = state.manifest;
    if (!manifest) return;
    const cycle = clamp(state.currentCycle, 0, manifest.timebase.total_cycles);
    const frame = selectFrame(cycle);
    const frameNo = frame ? frame.no : -1;
    const prevNo = state.activeFrame ? state.activeFrame.no : -2;
    const prevImage = state.activeFrame ? state.activeFrame.image : '';
    state.activeFrame = frame;
    if (force || frameNo !== prevNo || (frame && frame.image !== prevImage)) updateFrameUi();
    updatePlayhead();
    const now = performance.now();
    if (force || now - state.lastSlow >= 85) {
      state.lastSlow = now;
      renderSlowPanels();
    }
  }

  function updatePlayUi() {
    document.body.classList.toggle('playing', state.playing);
    els.btnPlay.setAttribute('aria-label', state.playing ? '暂停' : '播放');
    els.btnPlay.title = state.playing ? '暂停 (Space)' : '播放 (Space)';
  }

  function pausePlayback() {
    state.playing = false;
    if (state.rafId) {
      cancelAnimationFrame(state.rafId);
      state.rafId = null;
    }
  }

  function startPlayback() {
    const manifest = state.manifest;
    if (!manifest) return;
    const total = manifest.timebase.total_cycles;
    if (state.currentCycle >= total - 1) state.currentCycle = 0;
    state.playing = true;
    state.lastTs = performance.now();
    updatePlayUi();
    renderMoment(true);
    state.rafId = requestAnimationFrame(playTick);
  }

  function playTick(timestamp) {
    if (!state.playing || !state.manifest) return;
    const timebase = state.manifest.timebase;
    const dt = Math.min(0.1, Math.max(0, (timestamp - state.lastTs) / 1000));
    state.lastTs = timestamp;
    state.currentCycle += dt * timebase.cycles_per_second * state.playbackRate;
    if (state.currentCycle >= timebase.total_cycles) {
      state.currentCycle = timebase.total_cycles;
      renderMoment(false);
      pausePlayback();
      updatePlayUi();
      renderMoment(true);
      updateHash();
      return;
    }
    renderMoment(false);
    state.rafId = requestAnimationFrame(playTick);
  }

  function togglePlay() {
    if (!state.manifest) return;
    if (state.playing) {
      pausePlayback();
      updatePlayUi();
      renderMoment(true);
      updateHash();
    } else {
      startPlayback();
    }
  }

  function seekToCycle(cycle, options = {}) {
    const manifest = state.manifest;
    if (!manifest) return;
    pausePlayback();
    state.currentCycle = clamp(Number(cycle) || 0, 0, manifest.timebase.total_cycles);
    updatePlayUi();
    renderMoment(true);
    if (options.hash !== false) updateHash();
  }

  function stepSecond(direction) {
    const manifest = state.manifest;
    if (!manifest) return;
    const tb = manifest.timebase;
    const cps = tb.cycles_per_second;
    const total = tb.total_cycles;
    const maxSecond = tb.max_second;
    const sec = Math.min(maxSecond, Math.floor((state.currentCycle + 1e-6) / cps));
    let target;
    if (direction < 0) {
      const atStart = Math.abs(state.currentCycle - sec * cps) < 1;
      target = atStart ? sec - 1 : sec;
    } else {
      target = sec + 1;
    }
    target = clamp(target, 0, maxSecond);
    seekToCycle(Math.min(total, target * cps));
  }

  function seekSecondFromPointer(event) {
    const manifest = state.manifest;
    if (!manifest) return;
    const tb = manifest.timebase;
    const rect = els.tlTrack.getBoundingClientRect();
    if (rect.width <= 0) return;
    const ratio = clamp((event.clientX - rect.left) / rect.width, 0, 1);
    const raw = ratio * tb.duration_seconds;
    let second = clamp(Math.round(raw), 0, tb.max_second);
    // The far right edge of an exact integer duration maps to the boundary second.
    if (ratio > 0.985 && Math.abs(tb.duration_seconds - tb.max_second) < 1e-6) second = tb.max_second;
    seekToCycle(Math.min(tb.total_cycles, second * tb.cycles_per_second), { hash: false });
  }

  function updateHash() {
    if (!state.manifest) return;
    const tb = state.manifest.timebase;
    const cycle = clamp(state.currentCycle, 0, tb.total_cycles);
    const sec = Math.min(tb.max_second, Math.floor(cycle / tb.cycles_per_second));
    const boundary = Math.min(tb.total_cycles, sec * tb.cycles_per_second);
    let hash = `rec=${encodeURIComponent(state.recId)}&sec=${sec}`;
    if (Math.abs(cycle - boundary) > 0.75) hash += `&cycle=${Math.round(cycle)}`;
    if (state.activeTab && state.activeTab !== 'overview') hash += `&tab=${state.activeTab}`;
    try { window.history.replaceState(null, '', `#${hash}`); } catch (_err) { /* ignore */ }
  }

  // ------------------------------------------------------------------ tabs
  function activateTab(name, options = {}) {
    const valid = ['overview', 'events', 'uart', 'log'];
    const tab = valid.includes(name) ? name : 'overview';
    state.activeTab = tab;
    document.querySelectorAll('.tab-btn').forEach((button) => {
      const active = button.dataset.tab === tab;
      button.classList.toggle('active', active);
      button.setAttribute('aria-selected', active ? 'true' : 'false');
    });
    document.querySelectorAll('.tab-panel').forEach((panel) => {
      panel.classList.toggle('active', panel.id === `tab-${tab}`);
    });
    els.tabHint.textContent = TAB_HINTS[tab] || '';
    if (tab === 'log') loadSimLog();
    if (!options.silent && state.manifest) updateHash();
  }

  function renderSimLog(text) {
    const lines = text.replace(/\r\n/g, '\n').split('\n');
    const start = Math.max(0, lines.length - 4000);
    const html = lines.slice(start).map((line) => {
      let cls = '';
      if (/^PASS\b|TB completed:/i.test(line)) cls = 'lg-pass';
      else if (/(^|\s)FAIL(\s|:|$)|%Fatal|%Error|Assertion failed/i.test(line)) cls = 'lg-fail';
      else if (/^(TRACE|REACH|VGA_TEXT|%Warning)/.test(line)) cls = 'lg-trace';
      else if (/^(emulator|emulate|PASS |FAIL )/.test(line)) cls = 'lg-emu';
      else if (/Warning/i.test(line)) cls = 'lg-warn';
      else if (/^(g\+\+|make|echo|rm |Verilator|-)|\/usr\/share\/verilator/.test(line)) cls = 'lg-dim';
      return `<span class="log-line ${cls}">${esc(line)}</span>`;
    }).join('\n');
    els.simLog.innerHTML = (start > 0 ? `<span class="log-line lg-warn">... 省略前面 ${start} 行，仅显示最后 4000 行 ...</span>\n` : '') + html;
  }

  async function loadSimLog() {
    const manifest = state.manifest;
    if (!manifest) return;
    const recId = manifest.id;
    if (state.logLoadedFor === recId) return;
    const logRel = manifest.outputs && manifest.outputs.sim_log;
    if (!logRel) {
      els.simLog.textContent = '该录像没有保存仿真日志（例如通过 rebuild 从旧 run 目录生成）。运行新仿真时会自动保存 sim.log。';
      state.logLoadedFor = recId;
      return;
    }
    if (state.logCache.has(recId)) {
      renderSimLog(state.logCache.get(recId));
      state.logLoadedFor = recId;
      return;
    }
    els.simLog.textContent = '正在加载 sim.log ...';
    try {
      const response = await fetch(recordingUrlFor(recId, logRel));
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const text = await response.text();
      state.logCache.set(recId, text);
      if (state.manifest && state.manifest.id === recId) {
        renderSimLog(text);
        state.logLoadedFor = recId;
      }
    } catch (error) {
      if (state.manifest && state.manifest.id === recId) {
        els.simLog.textContent = `无法加载仿真日志：${error.message}`;
        state.logLoadedFor = recId;
      }
    }
  }

  // ------------------------------------------------------------------ run modal / form
  function populatePresets() {
    if (!els.presetSelect) return;
    const options = state.testbenches.map((entry) => `<option value="${esc(entry.id)}">${esc(entry.name)}</option>`);
    options.push('<option value="__custom__">自定义 Testbench 路径…</option>');
    els.presetSelect.innerHTML = options.join('');
    if (!state.formInitialized && state.testbenches.length) {
      const preferred = (state.manifest && state.manifest.testbench && state.manifest.testbench.preset_id)
        || (state.testbenches.find((entry) => entry.id === 'seabios_post') ? 'seabios_post' : state.testbenches[0].id);
      applyPreset(preferred);
      state.formInitialized = true;
    }
  }

  function applyPreset(presetId) {
    if (!els.presetSelect) return;
    els.formError.classList.add('hidden');
    els.presetSelect.value = presetId;
    if (presetId === '__custom__') {
      state.selectedPreset = null;
      els.tbInput.value = '';
      els.topInput.value = '';
      els.cpsInput.value = '1000000';
      els.fpsInput.value = '12';
      els.nameInput.value = 'custom_run';
      els.plusargsList.innerHTML = '';
      addPlusargRow('', '', { placeholderKey: 'PARAM_NAME', placeholderValue: 'VALUE' });
      els.presetInfo.innerHTML = '<b>自定义 Testbench</b> · 在仓库内填写任意 .sv 路径。该 testbench 需要自行 <code>import emu_trace_pkg::*;</code> 并调用 <code>emu_trace_open()</code>，同时实例化 <code>emu_vga_recorder</code> 输出 <code>frames.log</code> 与 <code>frames/*.hex</code>。';
      return;
    }
    const entry = state.testbenches.find((item) => item.id === presetId);
    if (!entry) return;
    state.selectedPreset = entry;
    const defaults = entry.defaults || {};
    els.tbInput.value = entry.tb || '';
    els.topInput.value = entry.top || '';
    els.cpsInput.value = String(defaults.cycles_per_second ?? 1000000);
    els.fpsInput.value = String(defaults.video_fps ?? 12);
    els.nameInput.value = entry.id;
    els.plusargsList.innerHTML = '';
    (entry.plusargs || []).forEach((spec) => {
      addPlusargRow(spec.name, spec.default ?? '', {
        readOnlyKey: true,
        hint: [spec.label, spec.hint].filter(Boolean).join(' · '),
        label: spec.label || spec.name,
      });
    });
    if (!(entry.plusargs || []).length) {
      addPlusargRow('', '', { placeholderKey: 'PARAM_NAME', placeholderValue: 'VALUE' });
    }
    els.presetInfo.innerHTML = `<b>${esc(entry.name)}</b>${entry.tagline ? ` · ${esc(entry.tagline)}` : ''}<br>${esc(entry.description || '')}`;
  }

  function addPlusargRow(key, value, options = {}) {
    const row = document.createElement('div');
    row.className = 'plusarg-row';
    const keyInput = document.createElement('input');
    keyInput.type = 'text';
    keyInput.dataset.role = 'key';
    keyInput.placeholder = options.placeholderKey || 'KEY';
    keyInput.value = key;
    keyInput.spellcheck = false;
    keyInput.setAttribute('aria-label', 'Plusarg 名称');
    if (options.readOnlyKey) keyInput.readOnly = true;
    if (options.label) keyInput.title = `${options.label} (${key})`;
    else if (options.hint) keyInput.title = options.hint;
    const valueInput = document.createElement('input');
    valueInput.type = 'text';
    valueInput.dataset.role = 'value';
    valueInput.placeholder = options.placeholderValue || 'VALUE';
    valueInput.value = value;
    valueInput.spellcheck = false;
    valueInput.setAttribute('aria-label', 'Plusarg 值');
    if (options.hint) valueInput.title = options.hint;
    const remove = document.createElement('button');
    remove.type = 'button';
    remove.className = 'param-remove';
    remove.title = '移除此参数';
    remove.setAttribute('aria-label', '移除参数');
    remove.textContent = '×';
    row.append(keyInput, valueInput, remove);
    els.plusargsList.append(row);
  }

  function collectPlusargs() {
    const plusargs = {};
    els.plusargsList.querySelectorAll('.plusarg-row').forEach((row) => {
      const key = row.querySelector('[data-role="key"]').value.trim();
      const value = row.querySelector('[data-role="value"]').value.trim();
      if (key) plusargs[key] = value;
    });
    return plusargs;
  }

  function isModalOpen() {
    return !els.runModal.classList.contains('hidden');
  }

  function showFormView() {
    state.modalView = 'form';
    els.runFormWrap.classList.remove('hidden');
    els.runProgress.classList.add('hidden');
    els.formError.classList.add('hidden');
  }

  function showProgressView() {
    state.modalView = 'progress';
    els.runFormWrap.classList.add('hidden');
    els.runProgress.classList.remove('hidden');
  }

  function openFormModal(fromEmpty = false) {
    if (state.runningJobId) {
      openProgressForJob(state.lastJob);
      return;
    }
    if (fromEmpty) populatePresets();
    if (!state.formInitialized) {
      populatePresets();
      state.formInitialized = true;
    }
    if (els.presetSelect.options.length === 0) populatePresets();
    showFormView();
    els.runModal.classList.remove('hidden');
    document.body.style.overflow = 'hidden';
    window.setTimeout(() => { try { els.nameInput.focus(); els.nameInput.select(); } catch (_err) { /* ignore */ } }, 30);
  }

  function openProgressForJob(job) {
    if (!job) return;
    showProgressView();
    updateJobUI(job);
    els.runModal.classList.remove('hidden');
    document.body.style.overflow = 'hidden';
    if (job.status === 'running' || job.status === 'queued') {
      state.runningJobId = job.job_id;
      updateJobMini(job);
      if (!state.jobTimer) scheduleJobPoll(job.job_id);
    }
  }

  function closeModal() {
    els.runModal.classList.add('hidden');
    document.body.style.overflow = '';
  }

  async function handleRunSubmit(event) {
    event.preventDefault();
    els.formError.classList.add('hidden');
    const tb = els.tbInput.value.trim();
    const top = els.topInput.value.trim();
    const name = els.nameInput.value.trim();
    const cps = Number(els.cpsInput.value);
    const fps = Number(els.fpsInput.value);
    const fail = (message) => {
      els.formError.textContent = message;
      els.formError.classList.remove('hidden');
    };
    if (!tb) return fail('请选择测试台预设，或填写仓库内的 testbench 路径（例如 emulator/tbs/vga_testcard_emulator_tb.sv）。');
    if (!Number.isInteger(cps) || cps < 1) return fail('回放时间基准必须是正整数（cycles / 秒）。');
    if (!Number.isInteger(fps) || fps < 1 || fps > 60) return fail('录像帧率必须是 1–60 之间的整数。');
    if (name && !/^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$/.test(name)) return fail('录像名称只能包含字母、数字、下划线、点和短横线，且以字母或数字开头。');
    const plusargs = collectPlusargs();
    const payload = {
      tb,
      top: top || null,
      name: name || null,
      cycles_per_second: cps,
      video_fps: fps,
      plusargs,
    };
    els.btnSubmitRun.disabled = true;
    try {
      const response = await api('/api/run', { method: 'POST', body: JSON.stringify(payload) });
      startJobTracking(response.job);
    } catch (error) {
      if (error.data && error.data.active_job_id) {
        try {
          const job = await api(`/api/jobs/${encodeURIComponent(error.data.active_job_id)}`);
          startJobTracking(job);
          showToast('已有仿真在运行，已切换到该任务。', false);
          return;
        } catch (_err) { /* fall through */ }
      }
      fail(error.message || '启动仿真失败，请检查后端日志。');
    } finally {
      els.btnSubmitRun.disabled = false;
    }
  }

  // ------------------------------------------------------------------ job tracking
  function stageTitle(job) {
    const index = Number.isInteger(job.stage_index) ? job.stage_index : 0;
    return STAGE_TITLES[clamp(index, 0, 4)] || '正在运行仿真';
  }

  function stopJobTimer() {
    if (state.jobTimer) {
      window.clearTimeout(state.jobTimer);
      state.jobTimer = null;
    }
  }

  function startJobTracking(job) {
    const liveVga = document.getElementById('liveVga');
    if (liveVga) liveVga.removeAttribute('src');
    const liveStatus = document.getElementById('liveVgaStatus');
    if (liveStatus) liveStatus.textContent = '实时 VGA（等待完整帧）';
    stopJobTimer();
    state.lastJob = job;
    state.runningJobId = job.job_id;
    showProgressView();
    updateJobUI(job);
    updateJobMini(job);
    els.runModal.classList.remove('hidden');
    document.body.style.overflow = 'hidden';
    if (job.status === 'success' || job.status === 'failed') {
      handleJobFinished(job);
      return;
    }
    scheduleJobPoll(job.job_id);
  }

  function resumeJob(activeJob) {
    if (!activeJob) return;
    state.lastJob = activeJob;
    state.runningJobId = activeJob.job_id;
    updateJobMini(activeJob);
    scheduleJobPoll(activeJob.job_id);
  }

  function scheduleJobPoll(jobId) {
    stopJobTimer();
    state.jobTimer = window.setTimeout(async () => {
      state.jobTimer = null;
      if (state.runningJobId !== jobId) return;
      try {
        const job = await api(`/api/jobs/${encodeURIComponent(jobId)}`);
        state.lastJob = job;
        updateJobUI(job);
        updateJobMini(job);
        if (job.status === 'success' || job.status === 'failed') {
          handleJobFinished(job);
          return;
        }
      } catch (error) {
        const previous = state.lastJob || {};
        const failedJob = {
          ...previous,
          job_id: jobId,
          status: 'failed',
          stage: '失败',
          error: error.message || '无法查询任务状态（服务器可能已重启）。',
          log_tail: previous.log_tail || [],
        };
        state.lastJob = failedJob;
        handleJobFinished(failedJob);
        return;
      }
      scheduleJobPoll(jobId);
    }, 600);
  }

  function updateJobMini(job) {
    if (!job) {
      els.jobMini.classList.add('hidden');
      return;
    }
    const running = job.status === 'running' || job.status === 'queued';
    els.jobMini.classList.remove('hidden', 'done', 'fail');
    if (running) {
      els.jobMiniText.textContent = `仿真中 · ${stageTitle(job).replace('正在', '')} ${Math.floor(job.elapsed_seconds || 0)}s`;
    } else if (job.status === 'success') {
      const duration = job.recording ? `${fmtNumber(job.recording.duration_seconds, 1)} s` : '';
      els.jobMiniText.textContent = `录制完成${duration ? ` · ${duration}` : ''}`;
      els.jobMini.classList.add('done');
    } else {
      els.jobMiniText.textContent = '上次仿真失败';
      els.jobMini.classList.add('fail');
    }
  }

  function updateJobUI(job) {
    if (!job) return;
    const running = job.status === 'running' || job.status === 'queued';
    const success = job.status === 'success';
    const failed = job.status === 'failed';
    const idx = Number.isInteger(job.stage_index) ? clamp(job.stage_index, 0, 4) : 0;
    const request = job.request || {};

    els.progressTitle.textContent = success ? '录制完成，已生成回放录像' : failed ? '仿真任务未能完成' : stageTitle(job);
    els.progressSub.textContent = `${request.tb || '—'} · top=${request.top || '—'} · 1 s = ${fmt(request.cycles_per_second || 0)} cycles · ${request.video_fps || '—'} fps`;
    els.progressElapsed.textContent = fmtNumber(job.elapsed_seconds || 0, 1);
    els.progressJobId.textContent = job.job_id || '';
    const liveVga = document.getElementById('liveVga');
    if (liveVga && (running || success) && job.job_id) {
      liveVga.onload = () => { document.getElementById('liveVgaStatus').textContent = '实时 VGA（最新完整帧）'; };
      liveVga.src = `/api/jobs/${encodeURIComponent(job.job_id)}/frame?t=${Date.now()}`;
    }

    Array.from(els.progressStages.children).forEach((item, index) => {
      item.classList.remove('active', 'done', 'failed');
      if (success) item.classList.add('done');
      else if (failed) {
        if (index < idx) item.classList.add('done');
        else if (index === Math.min(idx, 3)) item.classList.add('failed');
      } else if (index < idx) item.classList.add('done');
      else if (index === Math.min(idx, 3)) item.classList.add('active');
    });

    if (failed) {
      els.progressError.textContent = job.error || '仿真失败，未返回具体错误信息。';
      els.progressError.classList.remove('hidden');
    } else {
      els.progressError.classList.add('hidden');
    }

    const tail = Array.isArray(job.log_tail) ? job.log_tail : [];
    els.jobLog.textContent = tail.length ? tail.join('\n') : '等待仿真输出 ...';
    els.jobLog.scrollTop = els.jobLog.scrollHeight;

    if (success) {
      const rec = job.recording || {};
      const warnings = Number(rec.warnings || 0);
      els.progressResult.classList.remove('hidden', 'failed');
      els.progressResult.innerHTML = `<b>${esc(rec.title || rec.id || job.recording_id || '录像')}</b> 已生成 · 判定 <b>${esc(rec.verdict || 'PASS')}</b><br>
        时长 <b>${fmtNumber(rec.duration_seconds || 0, 3)} s</b> · 总周期 <b>${fmt(rec.total_cycles || 0)}</b> · 整秒 <b>0..${rec.max_second ?? '—'}</b> ·
        VGA 帧 <b>${rec.frames ?? '—'}</b>（唯一画面 ${rec.frames_changed ?? '—'}）${warnings ? ` · <span style="color:#ffcf8f">${warnings} 条时序告警</span>` : ''}<br>
        输出文件：MP4 ${rec.has_mp4 ? '已生成' : '未生成'} · GIF ${rec.has_gif ? '已生成' : '未生成'} · 海报 PNG 已生成`;
    } else if (failed) {
      els.progressResult.classList.remove('hidden');
      els.progressResult.classList.add('failed');
      els.progressResult.innerHTML = `<b>失败原因：</b>${esc(job.error || '未知错误')}<br>可返回修改参数后重新运行；完整编译日志见上方任务日志。`;
    } else {
      els.progressResult.classList.add('hidden');
    }

    els.btnBackground.classList.toggle('hidden', !running);
    els.btnRunAgain.classList.toggle('hidden', !success);
    els.btnOpenResult.classList.toggle('hidden', !success);
    els.btnBackToForm.classList.toggle('hidden', !failed);
  }

  function handleJobFinished(job) {
    const wasRunning = state.runningJobId === job.job_id;
    const shouldAutoOpen = !isModalOpen();
    state.runningJobId = null;
    stopJobTimer();
    state.lastJob = job;
    updateJobUI(job);
    updateJobMini(job);

    if (job.status === 'success') {
      const rec = job.recording || {};
      showToast(`录制完成：${rec.title || job.recording_id}（${fmtNumber(rec.duration_seconds || 0, 2)} s，${rec.frames ?? 0} 帧）`);
      refreshRecordings({ silent: true }).then(() => {
        if (shouldAutoOpen && state.runningJobId === null) {
          selectRecording(job.recording_id).catch((error) => showToast(`无法打开新录像：${error.message}`, true));
        }
      }).catch(() => { /* keep the completed job visible in the modal */ });
    } else if (wasRunning) {
      showToast(`仿真失败：${job.error || '未知错误'}`, true);
      refreshRecordings({ silent: true }).catch(() => {});
    }
  }

  async function openResultRecording() {
    const job = state.lastJob;
    if (!job || job.status !== 'success') return;
    const recId = job.recording_id;
    closeModal();
    try {
      await refreshRecordings({ silent: true });
      await selectRecording(recId, { tab: 'overview' });
      els.jobMini.classList.add('hidden');
    } catch (error) {
      showToast(`打开录像失败：${error.message}`, true);
    }
  }

  async function refreshRecordings(options = {}) {
    const data = await api('/api/state');
    applyState(data);
    if (!options.silent) showToast('录像列表已刷新');
    if (!state.recordings.length && !state.manifest) showEmptyState();
    return data;
  }

  // ------------------------------------------------------------------ events binding
  function bindEvents() {
    els.recordingSelect.addEventListener('change', () => {
      if (els.recordingSelect.value && els.recordingSelect.value !== state.recId) {
        selectRecording(els.recordingSelect.value, { tab: 'overview' }).catch((error) => showToast(`加载录像失败：${error.message}`, true));
      }
    });
    els.btnRefresh.addEventListener('click', () => {
      refreshRecordings({ silent: false }).catch((error) => showToast(`刷新失败：${error.message}`, true));
    });
    els.btnRun.addEventListener('click', () => openFormModal(false));
    els.jobMini.addEventListener('click', () => {
      if (state.lastJob) openProgressForJob(state.lastJob);
    });

    // Tabs
    document.querySelectorAll('.tab-btn').forEach((button) => {
      button.addEventListener('click', () => activateTab(button.dataset.tab));
    });

    // Transport
    els.btnPlay.addEventListener('click', togglePlay);
    els.btnPrevSec.addEventListener('click', () => stepSecond(-1));
    els.btnNextSec.addEventListener('click', () => stepSecond(1));
    els.speedGroup.addEventListener('click', (event) => {
      const button = event.target.closest('button[data-speed]');
      if (!button) return;
      state.playbackRate = Number(button.dataset.speed) || 1;
      els.speedGroup.querySelectorAll('button').forEach((item) => item.classList.toggle('active', item === button));
    });

    // Timeline scrubber
    els.tlTrack.addEventListener('pointerdown', (event) => {
      if (event.target.closest('.tl-marker')) return;
      event.preventDefault();
      pausePlayback();
      updatePlayUi();
      state.dragging = true;
      try { els.tlTrack.setPointerCapture(event.pointerId); } catch (_err) { /* ignore */ }
      seekSecondFromPointer(event);
    });
    els.tlTrack.addEventListener('pointermove', (event) => {
      if (!state.dragging) return;
      seekSecondFromPointer(event);
    });
    const endDrag = (event) => {
      if (!state.dragging) return;
      state.dragging = false;
      try { els.tlTrack.releasePointerCapture(event.pointerId); } catch (_err) { /* ignore */ }
      updateHash();
    };
    els.tlTrack.addEventListener('pointerup', endDrag);
    els.tlTrack.addEventListener('pointercancel', endDrag);
    els.tlMarkers.addEventListener('click', (event) => {
      const marker = event.target.closest('.tl-marker');
      if (!marker) return;
      event.stopPropagation();
      seekToCycle(Number(marker.dataset.cycle));
    });
    els.tlLabels.addEventListener('click', (event) => {
      const label = event.target.closest('.tl-label');
      if (!label) return;
      const second = Number(label.dataset.second);
      seekToCycle(Math.min(state.manifest.timebase.total_cycles, second * state.manifest.timebase.cycles_per_second));
    });

    // Filmstrip, events, overview jump targets, UART lines
    els.filmstrip.addEventListener('click', (event) => {
      const thumb = event.target.closest('.thumb');
      if (thumb) seekToCycle(Number(thumb.dataset.cycle));
    });
    els.eventsList.addEventListener('click', (event) => {
      const row = event.target.closest('.event-row');
      if (row) seekToCycle(Number(row.dataset.cycle));
    });
    els.tab_overview.addEventListener('click', (event) => {
      const target = event.target.closest('.milestone-item, tr[data-cycle]');
      if (target) seekToCycle(Number(target.dataset.cycle));
    });
    els.uartLines.addEventListener('click', (event) => {
      const line = event.target.closest('.uart-line');
      if (line) seekToCycle(Number(line.dataset.cycle));
    });

    // Modal
    els.btnCloseModal.addEventListener('click', closeModal);
    els.btnCancelRun.addEventListener('click', closeModal);
    els.btnBackground.addEventListener('click', closeModal);
    els.btnBackToForm.addEventListener('click', showFormView);
    els.btnRunAgain.addEventListener('click', showFormView);
    els.btnOpenResult.addEventListener('click', openResultRecording);
    els.runModal.addEventListener('click', (event) => {
      if (event.target === els.runModal) closeModal();
    });
    els.presetSelect.addEventListener('change', () => applyPreset(els.presetSelect.value));
    els.btnAddPlusarg.addEventListener('click', () => {
      addPlusargRow('', '', {});
      const rows = els.plusargsList.querySelectorAll('.plusarg-row');
      const last = rows[rows.length - 1];
      if (last) last.querySelector('[data-role="key"]').focus();
    });
    els.plusargsList.addEventListener('click', (event) => {
      const remove = event.target.closest('.param-remove');
      if (remove) remove.closest('.plusarg-row').remove();
    });
    els.runForm.addEventListener('submit', handleRunSubmit);

    // Keyboard shortcuts
    document.addEventListener('keydown', (event) => {
      if (isModalOpen()) {
        if (event.key === 'Escape') {
          event.preventDefault();
          closeModal();
        }
        return;
      }
      const target = event.target;
      const tag = target && target.tagName ? target.tagName.toLowerCase() : '';
      if (['input', 'textarea', 'select'].includes(tag) || event.ctrlKey || event.metaKey || event.altKey) return;
      if (!state.manifest) return;
      if (event.code === 'Space') {
        if (tag === 'button' || tag === 'a') return;
        event.preventDefault();
        togglePlay();
      } else if (event.key === 'ArrowLeft') {
        event.preventDefault();
        stepSecond(-1);
      } else if (event.key === 'ArrowRight') {
        event.preventDefault();
        stepSecond(1);
      } else if (event.key === 'Home') {
        event.preventDefault();
        seekToCycle(0);
      } else if (event.key === 'End') {
        event.preventDefault();
        seekToCycle(state.manifest.timebase.total_cycles);
      }
    });
  }

  document.addEventListener('DOMContentLoaded', boot);
})();
