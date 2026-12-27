#!/usr/bin/env python3
import gi
import sys
import subprocess
import os
import cairo
import math
import datetime
import time
import signal

debug_log = open('/tmp/popup_debug.log', 'a')
sys.stdout = debug_log
sys.stderr = debug_log
def log(msg):
    print(f"[{datetime.datetime.now()}] {msg}")
    debug_log.flush()

gi.require_version('Gtk', '3.0')
try:
    gi.require_version('GtkLayerShell', '0.1')
    from gi.repository import GtkLayerShell
    HAS_LAYER_SHELL = True
except ValueError:
    HAS_LAYER_SHELL = False

from gi.repository import Gtk, Gdk, GLib

def run_cmd(cmd):
    try:
        return subprocess.check_output(cmd, shell=True, text=True).strip()
    except:
        return ""

pid = os.getpid()
mode = sys.argv[1].replace("--", "") if len(sys.argv) > 1 else ""
log(f"Starting popup.py with mode={mode} and pid={pid}")

# 1. Check recent close timestamp
last_close_file = f"/tmp/popup_close_{mode}"
if os.path.exists(last_close_file):
    try:
        with open(last_close_file, "r") as f:
            last_close = float(f.read().strip())
            if time.time() - last_close < 1.5:
                log("Exiting because it was just closed (focus-out toggle)")
                sys.exit(0)
    except Exception as e:
        log(f"Timestamp error: {e}")

# 2. Check PID file for existing process
pid_file = f"/tmp/waybar_popup_{mode}.pid"
if os.path.exists(pid_file):
    try:
        with open(pid_file, "r") as f:
            old_pid = int(f.read().strip())
        
        if old_pid != pid and os.path.exists(f"/proc/{old_pid}"):
            cmdline = run_cmd(f"cat /proc/{old_pid}/cmdline 2>/dev/null").replace('\x00', ' ')
            if mode in cmdline:
                log(f"Found existing process {old_pid} for mode {mode}. Sending SIGUSR1 and exiting.")
                os.kill(old_pid, signal.SIGUSR1)
                sys.exit(0)
            else:
                log(f"Process {old_pid} exists but cmdline doesn't match mode. Killing it.")
                os.kill(old_pid, signal.SIGKILL)
    except Exception as e:
        log(f"PID file logic error: {e}")

# Write our own PID
with open(pid_file, "w") as f:
    f.write(str(pid))


class PopupWindow(Gtk.Window):
    def __init__(self, mode):
        super().__init__(type=Gtk.WindowType.TOPLEVEL)
        self.mode = mode
        
        self.set_decorated(False)
        self.set_type_hint(Gdk.WindowTypeHint.DIALOG)
        
        self.set_app_paintable(True)
        screen = self.get_screen()
        visual = screen.get_rgba_visual()
        if visual and screen.is_composited():
            self.set_visual(visual)
        
        if HAS_LAYER_SHELL:
            GtkLayerShell.init_for_window(self)
            GtkLayerShell.set_layer(self, GtkLayerShell.Layer.TOP)
            GtkLayerShell.set_namespace(self, "waybar-popup")
            
            if mode == "sidebar":
                GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.LEFT, True)
                GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.TOP, True)
                GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.BOTTOM, True)
                GtkLayerShell.set_margin(self, GtkLayerShell.Edge.TOP, 0)
                GtkLayerShell.set_margin(self, GtkLayerShell.Edge.BOTTOM, 0)
                GtkLayerShell.set_margin(self, GtkLayerShell.Edge.LEFT, 0)
            elif mode == "right-sidebar":
                GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.RIGHT, True)
                GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.TOP, True)
                GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.BOTTOM, True)
                GtkLayerShell.set_margin(self, GtkLayerShell.Edge.TOP, 0)
                GtkLayerShell.set_margin(self, GtkLayerShell.Edge.BOTTOM, 0)
                GtkLayerShell.set_margin(self, GtkLayerShell.Edge.RIGHT, 0)
            else:
                GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.TOP, True)
                if mode in ["calendar", "clock"]:
                    pass
                else:
                    GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.RIGHT, True)
                    margin_right = 100 if mode == "volume" else 150
                    GtkLayerShell.set_margin(self, GtkLayerShell.Edge.RIGHT, margin_right)
                GtkLayerShell.set_margin(self, GtkLayerShell.Edge.TOP, 0)
                
            GtkLayerShell.set_keyboard_mode(self, GtkLayerShell.KeyboardMode.ON_DEMAND)
        
        self.connect("focus-out-event", self.close_with_animation)
        
        css = b"""
        window {
            background-color: transparent;
        }
        #main-box {
            background-color: rgba(30, 30, 46, 0.90);
            border: 2px solid #babbf1;
            border-top: none;
            border-radius: 0 0 12px 12px;
            padding: 8px;
        }
        #sidebar-box {
            background-color: rgba(30, 30, 46, 0.95);
            border: 2px solid #babbf1;
            border-left: none;
            border-radius: 0 16px 16px 0;
            padding: 25px;
        }
        #right-sidebar-box {
            background-color: rgba(30, 30, 46, 0.95);
            border: 2px solid #babbf1;
            border-right: none;
            border-radius: 16px 0 0 16px;
            padding: 25px;
        }
        #notepad {
            background-color: #1e1e2e;
            color: #c6d0f5;
            padding: 15px;
            border-radius: 12px;
            font-family: "JetBrainsMono Nerd Font", "JetBrains Mono", monospace;
            font-size: 11px;
            border: 1px solid #414559;
        }
        scale trough {
            background-color: #414559;
            border-radius: 8px;
            min-height: 6px;
        }
        scale highlight {
            background-color: #babbf1;
            border-radius: 8px;
        }
        scale slider {
            background-color: #c6d0f5;
            min-width: 14px;
            min-height: 14px;
            border-radius: 50%;
        }
        calendar {
            color: #c6d0f5;
        }
        calendar:selected {
            background-color: #babbf1;
            color: #303446;
        }
        switch {
            background-color: #414559;
            border-radius: 14px;
        }
        switch:checked {
            background-color: #babbf1;
        }
        """
        style_provider = Gtk.CssProvider()
        style_provider.load_from_data(css)
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(),
            style_provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        static_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.revealer = Gtk.Revealer()
        
        if mode == "sidebar":
            static_box.set_size_request(550, -1)
            self.revealer.set_transition_type(Gtk.RevealerTransitionType.SLIDE_RIGHT)
            self.revealer.set_transition_duration(100) # Slower for smoothness
            self.revealer.set_halign(Gtk.Align.START)
            self.revealer.set_valign(Gtk.Align.FILL)
        elif mode == "right-sidebar":
            static_box.set_size_request(370, -1)
            self.revealer.set_transition_type(Gtk.RevealerTransitionType.SLIDE_LEFT)
            self.revealer.set_transition_duration(100)
            self.revealer.set_halign(Gtk.Align.END)
            self.revealer.set_valign(Gtk.Align.FILL)
        else:
            if mode in ["volume", "brightness"]:
                static_box.set_size_request(200, 150)
            else:
                static_box.set_size_request(230, 250)
            self.revealer.set_transition_type(Gtk.RevealerTransitionType.SLIDE_DOWN)
            self.revealer.set_transition_duration(150)
            self.revealer.set_valign(Gtk.Align.START)

        static_box.pack_start(self.revealer, True, True, 0)
        self.add(static_box)

        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=15)
        if mode == "sidebar":
            vbox.set_name("sidebar-box")
        elif mode == "right-sidebar":
            vbox.set_name("right-sidebar-box")
        else:
            vbox.set_name("main-box")
            
        self.revealer.add(vbox)

        if mode == "sidebar":
            self.build_sidebar(vbox)
        elif mode == "right-sidebar":
            self.build_right_sidebar(vbox)
        elif mode == "volume":
            self.build_slider(vbox, "Volume")
        elif mode == "brightness":
            self.build_slider(vbox, "Brightness")
            self.build_nightlight_toggle(vbox)
        elif mode == "calendar":
            cal = Gtk.Calendar()
            vbox.pack_start(cal, True, True, 0)
        elif mode == "clock":
            hbox = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=20)
            hbox.set_margin_top(10)
            hbox.set_margin_bottom(10)
            hbox.set_margin_start(10)
            hbox.set_margin_end(10)
            vbox.pack_start(hbox, True, True, 0)
            
            self.clock_drawing = Gtk.DrawingArea()
            self.clock_drawing.set_size_request(100, 100)
            self.clock_drawing.connect("draw", self.draw_clock)
            hbox.pack_start(self.clock_drawing, False, False, 0)
            
            info_vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=5)
            info_vbox.set_valign(Gtk.Align.CENTER)
            hbox.pack_start(info_vbox, True, True, 0)
            
            self.time_label = Gtk.Label()
            self.time_label.set_halign(Gtk.Align.START)
            info_vbox.pack_start(self.time_label, False, False, 0)
            
            self.date_label = Gtk.Label()
            self.date_label.set_halign(Gtk.Align.START)
            info_vbox.pack_start(self.date_label, False, False, 0)
            
            self.update_clock()
            GLib.timeout_add_seconds(1, self.update_clock)
            
        self.setup_signals()
        self.connect("realize", self.on_realize)
        self.show_all()

    
    def build_right_sidebar(self, box):
        box.set_size_request(370, -1)
        lbl = Gtk.Label()
        lbl.set_markup("<span font='12' weight='bold' color='#c6d0f5'>Notifications</span>")
        lbl.set_halign(Gtk.Align.START)
        lbl.set_margin_bottom(20)
        box.pack_start(lbl, False, False, 0)

        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        
        notif_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        scroll.add(notif_box)
        
        empty_lbl = Gtk.Label()
        empty_lbl.set_markup("<span font='10' color='#a5adce'>You have no new notifications.</span>")
        empty_lbl.set_halign(Gtk.Align.CENTER)
        empty_lbl.set_valign(Gtk.Align.CENTER)
        empty_lbl.set_margin_top(50)
        notif_box.pack_start(empty_lbl, True, True, 0)
        
        box.pack_start(scroll, True, True, 0)
        
        # Add sliders at the bottom
        sliders_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=15)
        sliders_box.set_margin_top(20)
        
        self.build_horizontal_slider(sliders_box, "Brightness", "brightness")
        self.build_horizontal_slider(sliders_box, "Volume", "volume")
        
        box.pack_end(sliders_box, False, False, 0)

    def build_sidebar(self, box):
        # Time section
        hbox_clock = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=20)
        hbox_clock.set_margin_top(20)
        hbox_clock.set_margin_bottom(20)
        hbox_clock.set_halign(Gtk.Align.CENTER)
        box.pack_start(hbox_clock, False, False, 0)
        
        self.clock_drawing = Gtk.DrawingArea()
        self.clock_drawing.set_size_request(120, 120)
        self.clock_drawing.connect("draw", self.draw_clock)
        hbox_clock.pack_start(self.clock_drawing, False, False, 0)
        
        info_vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=5)
        info_vbox.set_valign(Gtk.Align.CENTER)
        hbox_clock.pack_start(info_vbox, False, False, 0)
        
        self.time_label = Gtk.Label()
        self.time_label.set_halign(Gtk.Align.START)
        info_vbox.pack_start(self.time_label, False, False, 0)
        
        self.date_label = Gtk.Label()
        self.date_label.set_halign(Gtk.Align.START)
        info_vbox.pack_start(self.date_label, False, False, 0)
        
        self.update_clock()
        GLib.timeout_add_seconds(1, self.update_clock)
        
        # Calendar
        cal = Gtk.Calendar()
        cal.set_margin_bottom(20)
        box.pack_start(cal, False, False, 0)
        
        # Notepad
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        scroll.set_shadow_type(Gtk.ShadowType.IN)
        
        self.textview = Gtk.TextView()
        self.textview.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        self.textview.set_name("notepad")
        self.textbuffer = self.textview.get_buffer()
        
        self.notes_file = os.path.expanduser("~/.cache/waybar_notes.txt")
        if os.path.exists(self.notes_file):
            try:
                with open(self.notes_file, "r") as f:
                    self.textbuffer.set_text(f.read())
            except:
                pass
                
        self.textbuffer.connect("changed", self.save_notes)
        
        scroll.add(self.textview)
        # Expand scroll to fill remaining space
        box.pack_start(scroll, True, True, 0)

    def save_notes(self, buffer):
        start, end = buffer.get_bounds()
        text = buffer.get_text(start, end, True)
        try:
            with open(self.notes_file, "w") as f:
                f.write(text)
        except Exception as e:
            log(f"Failed to save notes: {e}")
        
    def setup_signals(self):
        def sigusr1_handler(signum, frame):
            log("Received SIGUSR1. Initiating slide out animation.")
            GLib.idle_add(self.close_with_animation)
        signal.signal(signal.SIGUSR1, sigusr1_handler)

    def on_realize(self, widget):
        GLib.idle_add(self.start_reveal)

    def start_reveal(self):
        self.present()
        self.grab_focus()
        self.revealer.set_reveal_child(True)
        return False

    def close_with_animation(self, *args):
        if not hasattr(self, '_closing'):
            log("close_with_animation called.")
            self._closing = True
            try:
                with open(f"/tmp/popup_close_{self.mode}", "w") as f:
                    f.write(str(time.time()))
            except Exception as e:
                log(f"Failed to write close timestamp: {e}")
            self.revealer.set_reveal_child(False)
            GLib.timeout_add(self.revealer.get_transition_duration(), Gtk.main_quit)
        return False


    def build_horizontal_slider(self, box, name, slider_type):
        hbox = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        
        lbl = Gtk.Label(label=name)
        lbl.override_color(Gtk.StateFlags.NORMAL, Gdk.RGBA(0.77, 0.81, 0.96, 1.0))
        lbl.set_size_request(80, -1)
        lbl.set_halign(Gtk.Align.START)
        hbox.pack_start(lbl, False, False, 0)
        
        adj = Gtk.Adjustment(value=self.get_initial_value(slider_type), lower=0, upper=100, step_increment=1, page_increment=10)
        scale = Gtk.Scale(orientation=Gtk.Orientation.HORIZONTAL, adjustment=adj)
        scale.set_hexpand(True)
        scale.set_draw_value(False)
        scale.connect("value-changed", self.on_value_changed, slider_type)
        hbox.pack_start(scale, True, True, 0)

        box.pack_start(hbox, False, False, 0)

    def build_slider(self, box, name):
        lbl = Gtk.Label(label=name)
        lbl.override_color(Gtk.StateFlags.NORMAL, Gdk.RGBA(0.77, 0.81, 0.96, 1.0))
        box.pack_start(lbl, False, False, 0)
        
        self.adj = Gtk.Adjustment(value=self.get_initial_value(), lower=0, upper=100, step_increment=1, page_increment=10)
        scale = Gtk.Scale(orientation=Gtk.Orientation.HORIZONTAL, adjustment=self.adj)
        scale.set_size_request(120, -1)
        scale.set_draw_value(False)
        scale.connect("value-changed", self.on_value_changed)
        box.pack_start(scale, True, True, 0)

    def build_nightlight_toggle(self, box):
        hbox = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        hbox.set_margin_top(15)
        box.pack_start(hbox, False, False, 0)
        
        lbl = Gtk.Label(label="Nightlight")
        lbl.override_color(Gtk.StateFlags.NORMAL, Gdk.RGBA(0.77, 0.81, 0.96, 1.0))
        hbox.pack_start(lbl, False, False, 0)
        
        switch = Gtk.Switch()
        switch.set_active(bool(run_cmd("pgrep -x wlsunset")))
        switch.connect("notify::active", self.on_nightlight_toggled)
        hbox.pack_end(switch, False, False, 0)

    def on_nightlight_toggled(self, switch, gparam):
        if switch.get_active():
            subprocess.Popen(["wlsunset", "-t", "4000", "-T", "4001"])
        else:
            run_cmd("pkill -x wlsunset")

    def draw_clock(self, widget, cr):
        width = widget.get_allocated_width()
        height = widget.get_allocated_height()
        radius = min(width, height) / 2.0 - 5
        center_x, center_y = width / 2.0, height / 2.0
        
        now = datetime.datetime.now()
        
        cr.set_source_rgba(0.77, 0.81, 0.96, 1.0)
        cr.set_line_width(4.0)
        cr.arc(center_x, center_y, radius, 0, 2 * math.pi)
        cr.stroke()
        
        hours = now.hour % 12
        minutes = now.minute
        
        hour_angle = (hours + minutes / 60.0) * (math.pi / 6) - math.pi / 2
        cr.set_source_rgba(0.77, 0.81, 0.96, 1.0)
        cr.set_line_width(4.0)
        cr.set_line_cap(cairo.LINE_CAP_ROUND)
        cr.move_to(center_x, center_y)
        cr.line_to(center_x + radius * 0.5 * math.cos(hour_angle), 
                   center_y + radius * 0.5 * math.sin(hour_angle))
        cr.stroke()
        
        minute_angle = (minutes) * (math.pi / 30) - math.pi / 2
        cr.set_line_width(3.0)
        cr.move_to(center_x, center_y)
        cr.line_to(center_x + radius * 0.75 * math.cos(minute_angle), 
                   center_y + radius * 0.75 * math.sin(minute_angle))
        cr.stroke()
        
        return False
        
    def update_clock(self):
        if not hasattr(self, 'time_label'):
            return False
        now = datetime.datetime.now()
        time_str = now.strftime("%H:%M")
        self.time_label.set_markup(f"<span font='36' weight='bold' color='#c6d0f5'>{time_str}</span>")
        
        tzname = time.tzname[time.daylight]
        weekday = now.strftime("%A")
        self.date_label.set_markup(f"<span font='11' color='#babbf1'>{weekday}, {tzname}</span>")
        
        if hasattr(self, 'clock_drawing'):
            self.clock_drawing.queue_draw()
            
        return True

    def get_initial_value(self, slider_type=None):
        mode = slider_type if slider_type else self.mode
        if mode == "volume":
            out = run_cmd("wpctl get-volume @DEFAULT_AUDIO_SINK@")
            if "Volume:" in out:
                try:
                    vol = float(out.split(":")[1].strip().split()[0])
                    return vol * 100
                except:
                    return 50
        elif mode == "brightness":
            out = run_cmd("brightnessctl -m")
            if out:
                try:
                    return float(out.split(",")[3].replace("%", ""))
                except:
                    return 50
        return 50

    def on_value_changed(self, scroll, slider_type=None):
        val = int(scroll.get_value())
        mode = slider_type if slider_type else self.mode
        if mode == "volume":
            run_cmd(f"wpctl set-volume @DEFAULT_AUDIO_SINK@ {val}%")
        elif mode == "brightness":
            run_cmd(f"brightnessctl set {val}%")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(1)
    mode = sys.argv[1].replace("--", "")
    win = PopupWindow(mode)
    Gtk.main()
