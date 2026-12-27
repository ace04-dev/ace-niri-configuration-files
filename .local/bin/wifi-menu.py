#!/usr/bin/env python3

import subprocess
import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib


INTERFACE = "wlp3s0"


CSS = """
window {
    background-color: rgba(37, 37, 47, 0.96);
    color: #efefef;
    font-family: "JetBrainsMono Nerd Font";
    font-size: 10pt;
    border: 1px solid rgba(239, 239, 239, 0.22);
    border-radius: 16px;
}

label {
    color: #efefef;
}

button {
    background-image: none;
    background-color: rgba(37, 37, 47, 0.9);
    color: #efefef;
    border: 0.25px solid rgba(239, 239, 239, 0.18);
    border-radius: 4px;
    padding: 7px 10px;
    box-shadow: none;
}

button:hover {
    background-color: rgba(239, 239, 239, 0.9);
    color: #25252f;
    border-color: rgba(239, 239, 239, 0.28);
}

button:active {
    background-color: #efefef;
    color: #25252f;
}

entry {
    background-color: rgba(37, 37, 47, 0.9);
    color: #efefef;
    border: 0.25px solid rgba(239, 239, 239, 0.18);
    border-radius: 4px;
    padding: 7px 10px;
    box-shadow: none;
}

entry:focus {
    border-color: rgba(239, 239, 239, 0.35);
    box-shadow: none;
}

switch {
    min-width: 60px;
    min-height: 5px;
    padding: 0;
    margin: 0;
    border-radius: 10px;
    background-color: #30303a;
    border: 1px solid rgba(239, 239, 239, 0.18);
    box-shadow: none;
}

switch:checked {
    background-color: #babbf1;
    border-color: rgba(239, 239, 239, 0.20);
}

switch slider {
    min-width: 25px;
    min-height: 5px;
    margin: 1px;
    border-radius: 5px;
    background-color: #efefef;
    border: none;
    box-shadow: none;
}

switch:checked slider {
    background-color: #25252f;
}

separator {
    background-color: rgba(239, 239, 239, 0.16);
}

scrollbar {
    background-color: transparent;
}

scrollbar slider {
    background-color: rgba(239, 239, 239, 0.25);
    border-radius: 4px;
    min-width: 5px;
    min-height: 5px;
}
"""




def load_css():
    provider = Gtk.CssProvider()

    provider.load_from_data(
        CSS.encode()
    )

    Gtk.StyleContext.add_provider_for_screen(
        Gdk.Screen.get_default(),
        provider,
        Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
    )


def run_command(args):
    try:
        result = subprocess.run(
            args,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=15
        )
        return result.returncode, result.stdout.strip(), result.stderr.strip()
    except Exception as e:
        return 1, "", str(e)


def get_wifi_enabled():
    code, output, _ = run_command(["nmcli", "radio", "wifi"])
    return code == 0 and output == "enabled"


def set_wifi_enabled(enabled):
    run_command(["nmcli", "radio", "wifi", "on" if enabled else "off"])


def scan_networks():
    return run_command([
        "nmcli",
        "device",
        "wifi",
        "rescan",
        "ifname",
        INTERFACE
    ])


def get_current_connection():
    code, output, _ = run_command([
        "nmcli",
        "-t",
        "-g",
        "GENERAL.CONNECTION",
        "device",
        "show",
        INTERFACE
    ])

    if code != 0 or not output or output == "--":
        return ""

    return output


def get_networks():
    scan_networks()

    code, output, _ = run_command([
        "nmcli",
        "-t",
        "-f",
        "IN-USE,SSID,SIGNAL,SECURITY",
        "device",
        "wifi",
        "list",
        "ifname",
        INTERFACE,
        "--rescan",
        "no"
    ])

    if code != 0:
        return []

    networks = []
    seen = set()

    for line in output.splitlines():
        parts = line.split(":", 3)

        if len(parts) != 4:
            continue

        active, ssid, signal, security = parts

        if not ssid or ssid == "--":
            continue

        if ssid in seen:
            continue

        seen.add(ssid)

        networks.append({
            "ssid": ssid,
            "signal": signal,
            "security": security,
            "active": active == "*"
        })

    return networks


def saved_connection_exists(ssid):
    code, output, _ = run_command([
        "nmcli",
        "-t",
        "-f",
        "NAME,TYPE",
        "connection",
        "show"
    ])

    if code != 0:
        return False

    for line in output.splitlines():
        parts = line.rsplit(":", 1)

        if len(parts) == 2:
            name, conn_type = parts

            if name == ssid and conn_type == "802-11-wireless":
                return True

    return False


def connect_network(ssid, password=None):
    if password is None and saved_connection_exists(ssid):
        return run_command([
            "nmcli",
            "connection",
            "up",
            "id",
            ssid,
            "ifname",
            INTERFACE
        ])

    if password is None:
        return run_command([
            "nmcli",
            "device",
            "wifi",
            "connect",
            ssid,
            "ifname",
            INTERFACE
        ])

    return run_command([
        "nmcli",
        "device",
        "wifi",
        "connect",
        ssid,
        "password",
        password,
        "ifname",
        INTERFACE
    ])


def disconnect_network():
    return run_command([
        "nmcli",
        "device",
        "disconnect",
        INTERFACE
    ])


class WifiWindow(Gtk.Window):

    def __init__(self):
        super().__init__(title="Wi-Fi")

        self.set_default_size(430, 520)
        self.set_resizable(False)
        self.set_border_width(16)

        self.selected_ssid = None
        self.password_entry = None

        self.main_box = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL,
            spacing=10
        )

        self.add(self.main_box)

        self.build_header()
        self.build_network_area()
        self.build_footer()

        self.connect("key-press-event", self.on_key_press)

        self.refresh()

    def build_header(self):
        header = Gtk.Box(
            orientation=Gtk.Orientation.HORIZONTAL,
            spacing=8
        )

        title = Gtk.Label()
        title.set_markup("<b>Wi-Fi</b>")
        title.set_xalign(0)

        header.pack_start(title, True, True, 0)

        self.status_label = Gtk.Label()
        self.status_label.set_xalign(1)

        header.pack_end(self.status_label, False, False, 0)

        self.main_box.pack_start(header, False, False, 0)

    def build_network_area(self):
        self.scrolled = Gtk.ScrolledWindow()

        self.scrolled.set_policy(
            Gtk.PolicyType.NEVER,
            Gtk.PolicyType.AUTOMATIC
        )

        self.network_box = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL,
            spacing=6
        )

        self.scrolled.add(self.network_box)

        self.main_box.pack_start(
            self.scrolled,
            True,
            True,
            0
        )

    def build_footer(self):
        separator = Gtk.Separator(
            orientation=Gtk.Orientation.HORIZONTAL
        )

        self.main_box.pack_start(
            separator,
            False,
            False,
            4
        )

        footer = Gtk.Box(
            orientation=Gtk.Orientation.HORIZONTAL,
            spacing=8
        )

        scan_button = Gtk.Button(label="↻  Scan")

        scan_button.connect(
            "clicked",
            self.on_scan
        )

        footer.pack_start(
            scan_button,
            True,
            True,
            0
        )

        self.wifi_switch = Gtk.Switch()

        self.wifi_switch.set_active(
            get_wifi_enabled()
        )

        self.wifi_switch.connect(
            "state-set",
            self.on_wifi_toggle
        )

        wifi_box = Gtk.Box(
            orientation=Gtk.Orientation.HORIZONTAL,
            spacing=8
        )

        wifi_label = Gtk.Label(label="Wi-Fi")

        wifi_box.pack_start(
            wifi_label,
            False,
            False,
            0
        )

        wifi_box.pack_end(
            self.wifi_switch,
            False,
            False,
            0
        )

        footer.pack_end(
            wifi_box,
            False,
            False,
            0
        )

        self.main_box.pack_start(
            footer,
            False,
            False,
            0
        )

    def clear_networks(self):
        for child in self.network_box.get_children():
            self.network_box.remove(child)

    def refresh(self):
        enabled = get_wifi_enabled()

        self.wifi_switch.set_active(enabled)

        if not enabled:
            self.status_label.set_text("Off")
            self.clear_networks()

            label = Gtk.Label(
                label="Wi-Fi is turned off"
            )

            label.set_margin_top(30)
            label.set_margin_bottom(30)

            self.network_box.pack_start(
                label,
                False,
                False,
                0
            )

            self.network_box.show_all()
            return

        self.status_label.set_text("Scanning…")

        scan_networks()

        networks = get_networks()
        current = get_current_connection()

        self.clear_networks()

        self.status_label.set_text(
            f"{len(networks)} networks"
        )

        for network in networks:
            self.add_network(
                network,
                current
            )

        if not networks:
            label = Gtk.Label(
                label="No Wi-Fi networks found"
            )

            label.set_margin_top(30)
            label.set_margin_bottom(30)

            self.network_box.pack_start(
                label,
                False,
                False,
                0
            )

        self.network_box.show_all()

    def add_network(self, network, current):
        ssid = network["ssid"]
        signal = network["signal"]
        security = network["security"]

        is_connected = ssid == current

        row = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL,
            spacing=4
        )

        button = Gtk.Button()

        label = Gtk.Label()

        lock = "🔒 " if security else ""
        marker = "● " if is_connected else "○ "

        label.set_markup(
            f"<b>{marker}{lock}{ssid}</b>    {signal}%"
        )

        label.set_xalign(0)

        button.add(label)

        button.connect(
            "clicked",
            self.on_network_clicked,
            ssid
        )

        row.pack_start(
            button,
            False,
            False,
            0
        )

        if self.selected_ssid == ssid:
            self.add_controls(
                row,
                ssid,
                security,
                is_connected
            )

        self.network_box.pack_start(
            row,
            False,
            False,
            0
        )

    def add_controls(self, row, ssid, security, is_connected):
        controls = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL,
            spacing=6
        )

        controls.set_margin_left(24)
        controls.set_margin_right(8)
        controls.set_margin_bottom(6)

        if is_connected:
            disconnect = Gtk.Button(
                label="Disconnect"
            )

            disconnect.connect(
                "clicked",
                self.on_disconnect
            )

            controls.pack_start(
                disconnect,
                False,
                False,
                0
            )

        else:
            if not (
                self.selected_ssid == ssid
                and security
                and hasattr(self, "show_password")
                and self.show_password
            ):
                connect = Gtk.Button(
                    label="Connect"
                )

                connect.connect(
                    "clicked",
                    self.on_connect_clicked,
                    ssid,
                    security
                )

                controls.pack_start(
                    connect,
                    False,
                    False,
                    0
                )

        if self.password_entry is not None:
            if self.password_entry.get_parent() is not None:
                self.password_entry.get_parent().remove(
                    self.password_entry
                )

        if (
            self.selected_ssid == ssid
            and not is_connected
            and security
            and hasattr(self, "show_password")
            and self.show_password
        ):
            password_box = Gtk.Box(
                orientation=Gtk.Orientation.HORIZONTAL,
                spacing=6
            )

            self.password_entry = Gtk.Entry()

            self.password_entry.set_visibility(False)
            self.password_entry.set_placeholder_text(
                "Wi-Fi password"
            )

            self.password_entry.connect(
                "activate",
                self.on_password_activate,
                ssid
            )

            password_box.pack_start(
                self.password_entry,
                True,
                True,
                0
            )

            password_box.show_all()

            controls.pack_start(
                password_box,
                False,
                False,
                0
            )

            connect_password = Gtk.Button(
                label="Connect"
            )

            connect_password.connect(
                "clicked",
                self.on_password_connect,
                ssid
            )

            controls.pack_start(
                connect_password,
                False,
                False,
                0
            )

        row.pack_start(
            controls,
            False,
            False,
            0
        )

    def on_network_clicked(self, button, ssid):
        if self.selected_ssid == ssid:
            self.selected_ssid = None
            self.show_password = False
        else:
            self.selected_ssid = ssid
            self.show_password = False

        self.password_entry = None

        self.refresh()

    def on_connect_clicked(self, button, ssid, security):
        if security and saved_connection_exists(ssid):
            self.perform_connect(
                ssid,
                None
            )
            return

        if security:
            self.show_password = True
            self.password_entry = None
            self.refresh()

            GLib.idle_add(
                self.focus_password
            )

        else:
            self.perform_connect(
                ssid,
                None
            )

    def focus_password(self):
        if self.password_entry:
            self.password_entry.grab_focus()

        return False

    def on_password_activate(self, entry, ssid):
        password = entry.get_text()

        if password:
            self.perform_connect(
                ssid,
                password
            )

    def on_password_connect(self, button, ssid):
        if not self.password_entry:
            return

        password = self.password_entry.get_text()

        if password:
            self.perform_connect(
                ssid,
                password
            )

    def perform_connect(self, ssid, password):
        self.status_label.set_text(
            f"Connecting…"
        )

        code, _, error = connect_network(
            ssid,
            password
        )

        if code == 0:
            self.selected_ssid = None
            self.show_password = False
            self.password_entry = None
            self.refresh()
        else:
            self.status_label.set_text(
                "Connection failed"
            )

            dialog = Gtk.MessageDialog(
                transient_for=self,
                flags=Gtk.DialogFlags.MODAL,
                message_type=Gtk.MessageType.ERROR,
                buttons=Gtk.ButtonsType.OK,
                text="Failed to connect"
            )

            dialog.format_secondary_text(
                error if error else
                f"Could not connect to {ssid}."
            )

            dialog.run()
            dialog.destroy()

    def on_disconnect(self, button):
        disconnect_network()

        self.selected_ssid = None
        self.show_password = False
        self.password_entry = None

        self.refresh()

    def on_scan(self, button):
        self.refresh()

    def on_wifi_toggle(self, switch, state):
        set_wifi_enabled(state)

        if state:
            GLib.timeout_add(
                800,
                self.refresh
            )
        else:
            self.refresh()

        return False

    def on_key_press(self, widget, event):
        if event.keyval == Gdk.KEY_Escape:
            self.destroy()
            return True

        return False


load_css()

window = WifiWindow()
window.show_all()

Gtk.main()
