// Merge the wallpaper palette into VS Code's JSONC settings.
const fs = require('node:fs');
const path = require('node:path');

const [parserPath, palettePath, settingsPath, defaultsPath] = process.argv.slice(2);
const { applyEdits, modify, parse } = require(parserPath);

function readSettings() {
  try {
    return fs.readFileSync(settingsPath, 'utf8');
  } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw error;
  }
}

function isObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

const wal = JSON.parse(fs.readFileSync(palettePath, 'utf8'));
const original = readSettings();
const bom = original?.startsWith('\uFEFF') ? '\uFEFF' : '';
let updated = original === null ? '{}\n' : original.slice(bom.length);
const errors = [];
const settings = parse(updated, errors, { allowTrailingComma: true, allowEmptyContent: true }) ?? {};
if (errors.length || !isObject(settings)) {
  throw new Error('VS Code settings must contain a valid JSONC object.');
}

const indent = updated.match(/^(\t+| +)"/m)?.[1];
const options = {
  formattingOptions: {
    insertSpaces: !indent?.startsWith('\t'),
    tabSize: indent?.startsWith(' ') ? indent.length : 2,
    eol: updated.includes('\r\n') ? '\r\n' : '\n',
  },
};
function set(key, value) {
  updated = applyEdits(updated, modify(updated, key, value, options));
}

if (defaultsPath) {
  const defaults = JSON.parse(fs.readFileSync(defaultsPath, 'utf8'));
  for (const [key, value] of Object.entries(defaults)) {
    if (!Object.hasOwn(settings, key)) set([key], value);
  }
}

const bg = wal.special.background;
const fg = wal.special.foreground;
const c = wal.colors;
const colors = {};
colors['tab.activeBorderTop'] = '#00000000';
function assign(value, ...keys) {
  for (const key of keys) {
    colors[key] = value;
  }
}
assign(bg,
  'editor.background',
  'editorGutter.background',
  'sideBar.background',
  'sideBarSectionHeader.background',
  'activityBar.background',
  'activityBarTop.background',
  'titleBar.activeBackground',
  'titleBar.inactiveBackground',
  'editorGroupHeader.tabsBackground',
  'tab.inactiveBackground',
  'tab.border',
  'panel.background',
  'statusBar.background',
  'statusBar.noFolderBackground',
  'terminal.background',
  'button.foreground',
  'badge.foreground',
);
assign(fg,
  'foreground',
  'editor.foreground',
  'editorLineNumber.activeForeground',
  'editorCursor.foreground',
  'sideBar.foreground',
  'titleBar.activeForeground',
  'tab.activeForeground',
  'statusBar.foreground',
  'list.activeSelectionForeground',
  'terminal.foreground',
);
assign(c.color8,
  'descriptionForeground',
  'editorLineNumber.foreground',
  'titleBar.inactiveForeground',
  'tab.inactiveForeground',
);
assign(c.color5,
  'focusBorder',
  'activityBar.foreground',
  'activityBarTop.foreground',
  'activityBarTop.activeBorder',
  'panelTitle.activeBorder',
  'button.background',
  'badge.background',
  'textLink.foreground',
  'list.highlightForeground',
);
assign(c.color1, 'button.hoverBackground');
assign(c.color8 + '33',
  'sideBar.border',
  'sideBarSectionHeader.border',
  'editorGroup.border',
  'panel.border',
  'statusBar.border',
  'list.inactiveSelectionBackground',
);
assign(c.color8 + '26',
  'editor.lineHighlightBackground',
  'list.hoverBackground',
);
assign(c.color6 + '44',
  'editor.selectionBackground',
  'list.activeSelectionBackground',
);
assign(c.color8 + '55', 'input.border');
// Blend opaque surfaces, since VS Code does not support Zed's window transparency.
function blend(a, b, weight) {
  return '#' + [1, 3, 5].map(i => Math.round(
    parseInt(a.slice(i, i + 2), 16) * (1 - weight) +
    parseInt(b.slice(i, i + 2), 16) * weight
  ).toString(16).padStart(2, '0')).join('');
}
assign(blend(bg, c.color8, 0.4),
  'tab.activeBackground',
  'statusBar.debuggingBackground',
);
assign(blend(bg, c.color8, 0.28), 'tab.unfocusedActiveBackground');
assign(blend(bg, c.color8, 0.12),
  'input.background',
  'dropdown.background',
  'quickInput.background',
  'editorWidget.background',
  'notifications.background',
);
const ansi = ['Black', 'Red', 'Green', 'Yellow', 'Blue', 'Magenta', 'Cyan', 'White'];
ansi.forEach((name, i) => {
  colors['terminal.ansi' + name] = c['color' + i];
  colors['terminal.ansiBright' + name] = c['color' + (i + 8)];
});

const colorKey = 'workbench.colorCustomizations';
const existingColors = settings[colorKey];
if (isObject(existingColors)) {
  for (const [key, value] of Object.entries(colors)) {
    if (existingColors[key] !== value) set([colorKey, key], value);
  }
} else {
  set([colorKey], colors);
}

updated = bom + updated;
if (original === updated) return;

fs.mkdirSync(path.dirname(settingsPath), { recursive: true });
const temporary = settingsPath + '.pywal-' + process.pid;
try {
  fs.writeFileSync(temporary, updated, { mode: 0o600 });
  if (readSettings() !== original) {
    throw new Error('VS Code settings changed during the palette update. Try again.');
  }
  if (original !== null && !fs.existsSync(settingsPath + '.before-pywal')) {
    fs.copyFileSync(settingsPath, settingsPath + '.before-pywal', fs.constants.COPYFILE_EXCL);
  }
  fs.renameSync(temporary, settingsPath);
} finally {
  fs.rmSync(temporary, { force: true });
}
