import json
import os
from pathlib import Path
import subprocess
import sys
import threading
import time


GIB = 1024 ** 3
MIB = 1024 ** 2
PANEL_WIDTH = 300
REFRESH_SECONDS = 2
NO_DATA = '—'
ROWS = ('Процессор', 'Видеокарта', 'Видеопамять', 'ОЗУ', 'Своп', 'Диск /', 'Сеть')


def read(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return ''


def number(value):
    try:
        return int(value)
    except ValueError:
        return None


def cpu_sample():
    values = tuple(map(int, read('/proc/stat').splitlines()[0].split()[1:9]))
    return sum(values), values[3] + values[4]


def cpu_temperature():
    for sensor in Path('/sys/class/hwmon').glob('hwmon*'):
        if read(sensor / 'name') in ('k10temp', 'coretemp', 'zenpower'):
            values = [number(read(entry)) for entry in sensor.glob('temp*_input')]
            temperatures = [value / 1000 for value in values if value is not None]
            if temperatures:
                return max(temperatures)
    return None


def gpu_stats():
    smi = Path('/run/current-system/sw/bin/nvidia-smi')
    if smi.is_file():
        try:
            result = subprocess.run(
                [str(smi), '--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total',
                 '--format=csv,noheader,nounits'],
                capture_output=True, text=True, timeout=1.5, check=True,
            )
            usage, temp, used, total = map(number, result.stdout.splitlines()[0].split(','))
            return usage, temp, used, total
        except (OSError, ValueError, IndexError, subprocess.SubprocessError):
            pass
    for device in sorted(Path('/sys/class/drm').glob('card[0-9]*/device')):
        usage = number(read(device / 'gpu_busy_percent'))
        if usage is None:
            continue
        sensor = next(device.glob('hwmon/hwmon*/temp1_input'), None)
        temp = number(read(sensor)) if sensor is not None else None
        used = number(read(device / 'mem_info_vram_used'))
        total = number(read(device / 'mem_info_vram_total'))
        return (
            usage, None if temp is None else temp / 1000,
            None if used is None else used / MIB, None if total is None else total / MIB,
        )
    return None, None, None, None


def network_counters():
    counters = {}
    for line in read('/proc/net/dev').splitlines()[2:]:
        name, _, data = line.partition(':')
        interface = Path('/sys/class/net') / name.strip()
        if (interface / 'device').exists():
            fields = data.split()
            counters[interface.name] = (int(fields[0]), int(fields[8]))
    return counters


def counters():
    return time.monotonic(), cpu_sample(), network_counters()


def percentage(value):
    return NO_DATA if value is None else f'{value:.0f}%'


def degrees(value):
    return '' if value is None else f'{value:.0f} °C'


def capacity(used, total):
    return f'{used:.1f} / {total:.1f} ГиБ'


def rate(value):
    if value >= MIB:
        return f'{value / MIB:.1f} МиБ/с'
    return f'{value / 1024:.0f} КиБ/с'


def snapshot(previous):
    current = counters()
    now, (cpu_ticks, cpu_idle), network = current
    last_time, (last_cpu, last_idle), last_network = previous
    delta = max(1, cpu_ticks - last_cpu)
    cpu = max(0, min(100, 100 * (1 - (cpu_idle - last_idle) / delta)))
    memory = {key: int(rest.split()[0]) for line in read('/proc/meminfo').splitlines()
              for key, _, rest in [line.partition(':')]}
    gpu, gpu_temp, vram_used, vram_total = gpu_stats()

    elapsed = max(0.001, now - last_time)
    received, sent = 0, 0
    for device in network.keys() & last_network.keys():
        rx, tx = network[device]
        previous_rx, previous_tx = last_network[device]
        received += max(0, rx - previous_rx)
        sent += max(0, tx - previous_tx)

    disk = os.statvfs('/')
    disk_used = disk.f_blocks - disk.f_bfree
    disk_available = disk.f_bavail * disk.f_frsize / GIB
    disk_percent = 100 * disk_used / max(1, disk_used + disk.f_bavail)

    ram_total = memory['MemTotal'] / MIB
    ram_used = ram_total - memory['MemAvailable'] / MIB
    swap_total = memory['SwapTotal'] / MIB
    swap_used = swap_total - memory['SwapFree'] / MIB
    return current, (
        (percentage(cpu), degrees(cpu_temperature())),
        (percentage(gpu), degrees(gpu_temp)),
        (capacity(vram_used / 1024, vram_total / 1024)
         if vram_used is not None and vram_total else NO_DATA, ''),
        (capacity(ram_used, ram_total), ''),
        (capacity(swap_used, swap_total) if swap_total else 'выкл.', ''),
        (percentage(disk_percent), f'{disk_available:.0f} ГиБ своб.'),
        (f'↓ {rate(received / elapsed)}' if network else NO_DATA,
         f'↑ {rate(sent / elapsed)}' if network else ''),
    )


def main():
    if '--print' in sys.argv:
        previous = counters()
        time.sleep(0.3)
        print(json.dumps(dict(zip(ROWS, snapshot(previous)[1])), ensure_ascii=False))
        return

    import gi
    gi.require_version('Gdk', '3.0')
    gi.require_version('Gtk', '3.0')
    gi.require_version('GtkLayerShell', '0.1')
    from gi.repository import Gdk, GLib, Gtk, GtkLayerShell

    class Panel(Gtk.Application):
        def __init__(self):
            super().__init__(application_id='local.ivan.SystemPanel')
            self.window = None
            self.stopped = threading.Event()
            self.opacity_tick = None
            self.connect('activate', self.activate_panel)

        def close(self, *_):
            if self.stopped.is_set():
                return
            self.stopped.set()
            self.fade_to(0, 115, self.quit)

        def fade_to(self, opacity, duration_ms, on_done=None):
            if self.opacity_tick is not None:
                self.body.remove_tick_callback(self.opacity_tick)
                self.opacity_tick = None
            start = self.body.get_opacity()
            animate = self.body.get_settings().get_property('gtk-enable-animations')
            if not animate or start == opacity:
                self.body.set_opacity(opacity)
                if on_done is not None:
                    on_done()
                return
            started = GLib.get_monotonic_time()

            def tick(widget, clock):
                fraction = max(0, min(1, (clock.get_frame_time() - started) / (duration_ms * 1000)))
                widget.set_opacity(start + (opacity - start) * fraction)
                if fraction < 1:
                    return True
                self.opacity_tick = None
                if on_done is not None:
                    GLib.idle_add(on_done)
                return False

            self.opacity_tick = self.body.add_tick_callback(tick)

        def on_key(self, _window, event):
            if event.keyval == Gdk.KEY_Escape:
                self.close()
                return True
            return False

        def place(self):
            GtkLayerShell.init_for_window(self.window)
            GtkLayerShell.set_namespace(self.window, 'system-panel')
            GtkLayerShell.set_layer(self.window, GtkLayerShell.Layer.OVERLAY)
            GtkLayerShell.set_keyboard_mode(self.window, GtkLayerShell.KeyboardMode.ON_DEMAND)
            GtkLayerShell.set_anchor(self.window, GtkLayerShell.Edge.TOP, True)
            GtkLayerShell.set_anchor(self.window, GtkLayerShell.Edge.RIGHT, True)
            GtkLayerShell.set_exclusive_zone(self.window, -1)
            GtkLayerShell.set_margin(self.window, GtkLayerShell.Edge.TOP, 58)

            right = 16
            try:
                monitors = json.loads(subprocess.check_output(['hyprctl', '-j', 'monitors'], timeout=1))
                cursor = json.loads(subprocess.check_output(['hyprctl', '-j', 'cursorpos'], timeout=1))
                monitor = next(m for m in monitors if m['focused'])
                display = self.window.get_display()
                for index in range(display.get_n_monitors()):
                    output = display.get_monitor(index)
                    geometry = output.get_geometry()
                    if (geometry.x, geometry.y) == (monitor['x'], monitor['y']):
                        GtkLayerShell.set_monitor(self.window, output)
                        break
                width = monitor['width'] / monitor['scale']
                cursor_x = cursor['x'] - monitor['x']
                right = int(max(10, min(width - PANEL_WIDTH - 10, width - cursor_x - PANEL_WIDTH / 2)))
            except (OSError, ValueError, KeyError, StopIteration, subprocess.SubprocessError):
                pass
            GtkLayerShell.set_margin(self.window, GtkLayerShell.Edge.RIGHT, right)

        def apply_style(self):
            css = Gtk.CssProvider()
            css.load_from_data(b'''
                #system-panel { background: transparent; }
                #system-panel * {
                    font-family: "JetBrainsMono Nerd Font";
                    font-size: 11px;
                    color: #ececf1;
                }
                #panel-body {
                    background: rgba(26, 27, 33, 0.92);
                    border: 1px solid rgba(255,255,255,0.22);
                    border-radius: 14px;
                    padding: 8px 11px 9px;
                }
                #system-panel .heading { font-size: 12px; font-weight: bold; }
                #system-panel .name, #system-panel .detail { color: #bec0cb; }
                #system-panel .value { font-weight: 600; }
                #system-panel separator {
                    margin: 3px 0 4px;
                    background: rgba(255,255,255,0.15);
                    min-height: 1px;
                }
                #system-panel button {
                    background: transparent;
                    border: none;
                    border-radius: 6px;
                    min-width: 22px;
                    min-height: 22px;
                    padding: 0;
                    box-shadow: none;
                }
                #system-panel button:hover { background: rgba(255,255,255,0.16); }
            ''')
            Gtk.StyleContext.add_provider_for_screen(
                self.window.get_screen(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
            )

        def activate_panel(self, *_):
            if self.window is not None:
                self.close()
                return

            self.window = Gtk.ApplicationWindow(application=self)
            self.window.set_title('Системный монитор')
            self.window.set_name('system-panel')
            self.window.set_decorated(False)
            self.window.set_app_paintable(True)
            visual = self.window.get_screen().get_rgba_visual()
            if visual is not None:
                self.window.set_visual(visual)
            self.window.set_default_size(PANEL_WIDTH, -1)
            self.window.set_resizable(False)
            self.window.connect('key-press-event', self.on_key)
            self.place()
            self.apply_style()

            body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
            body.set_name('panel-body')
            self.window.add(body)
            self.body = body

            header = Gtk.Box()
            title = Gtk.Label(label='Система', xalign=0)
            title.get_style_context().add_class('heading')
            header.pack_start(title, True, True, 0)
            close = Gtk.Button(label='×')
            close.get_accessible().set_name('Закрыть')
            close.connect('clicked', self.close)
            header.pack_end(close, False, False, 0)
            body.pack_start(header, False, False, 0)
            body.pack_start(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL), False, False, 0)

            self.fields = []
            for name in ROWS:
                row = Gtk.Box(spacing=8)
                label = Gtk.Label(label=name, xalign=0)
                label.get_style_context().add_class('name')
                row.pack_start(label, True, True, 0)
                value = Gtk.Label(label=NO_DATA)
                value.get_style_context().add_class('value')
                detail = Gtk.Label()
                detail.get_style_context().add_class('detail')
                row.pack_end(detail, False, False, 0)
                row.pack_end(value, False, False, 0)
                body.pack_start(row, False, False, 0)
                self.fields.append((value, detail))

            body.set_opacity(0)
            self.window.show_all()
            self.fade_to(1, 135)
            threading.Thread(target=self.sample_loop, daemon=True).start()

        def sample_loop(self):
            previous = counters()
            if self.stopped.wait(0.25):
                return
            while not self.stopped.is_set():
                try:
                    previous, data = snapshot(previous)
                    GLib.idle_add(self.update, data)
                except (OSError, ValueError, KeyError, IndexError):
                    pass
                self.stopped.wait(REFRESH_SECONDS)

        def update(self, data):
            if not self.stopped.is_set():
                for (value, detail), (text, note) in zip(self.fields, data, strict=True):
                    value.set_text(text)
                    detail.set_text(note)
                    detail.set_visible(bool(note))
            return False

    Panel().run([sys.argv[0]])


if __name__ == '__main__':
    main()
