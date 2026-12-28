#!/usr/bin/env python3
"""Configure the Snotee custom URL protocol for generated Flutter runners."""

from __future__ import annotations

import argparse
import plistlib
import re
from pathlib import Path


def configure_plist(path: Path, *, disable_flutter_deep_links: bool = False) -> None:
    if not path.is_file():
        raise SystemExit(f"Expected generated plist not found: {path}")
    with path.open("rb") as source:
        data = plistlib.load(source)

    url_types = data.setdefault("CFBundleURLTypes", [])
    found = False
    for entry in url_types:
        schemes = entry.get("CFBundleURLSchemes", [])
        if "snotee" in schemes:
            found = True
            break
    if not found:
        url_types.append(
            {
                "CFBundleURLName": "com.snote.snotee.bridge",
                "CFBundleURLSchemes": ["snotee"],
            }
        )

    if disable_flutter_deep_links:
        # app_links owns custom-scheme dispatch on iOS; avoid Flutter's competing handler.
        data["FlutterDeepLinkingEnabled"] = False

    with path.open("wb") as destination:
        plistlib.dump(data, destination, fmt=plistlib.FMT_XML, sort_keys=False)
    print(f"Configured snotee:// in {path}")


def configure_linux(path: Path) -> None:
    if not path.is_file():
        raise SystemExit(f"Expected generated Linux runner not found: {path}")
    source = path.read_text()

    if "G_APPLICATION_HANDLES_COMMAND_LINE | G_APPLICATION_HANDLES_OPEN" not in source:
        if "G_APPLICATION_NON_UNIQUE" not in source:
            raise SystemExit("Linux runner no longer has the expected G_APPLICATION_NON_UNIQUE flag.")
        source = source.replace(
            "G_APPLICATION_NON_UNIQUE",
            "G_APPLICATION_HANDLES_COMMAND_LINE | G_APPLICATION_HANDLES_OPEN",
            1,
        )

    activate_pattern = re.compile(
        r"(static void my_application_activate\(GApplication\* application\)\s*\{)"
    )
    if "// Snotee bridge: focus the existing window for incoming URLs." not in source:
        match = activate_pattern.search(source)
        if not match:
            raise SystemExit("Could not find my_application_activate in the generated Linux runner.")
        activation = """
  // Snotee bridge: focus the existing window for incoming URLs.
  GList* windows = gtk_application_get_windows(GTK_APPLICATION(application));
  if (windows != NULL) {
    gtk_window_present(GTK_WINDOW(windows->data));
    return;
  }
"""
        source = source[: match.end()] + activation + source[match.end() :]

    local_pattern = re.compile(
        r"(static gboolean my_application_local_command_line\([^)]*\)\s*\{)(.*?)(\n\})",
        re.DOTALL,
    )
    match = local_pattern.search(source)
    if not match:
        raise SystemExit("Could not find my_application_local_command_line in the generated Linux runner.")
    body = match.group(2)
    if "return FALSE;" not in body:
        if "return TRUE;" not in body:
            raise SystemExit("Unexpected Linux local command-line return value.")
        body = body.rsplit("return TRUE;", 1)[0] + "return FALSE;" + body.rsplit("return TRUE;", 1)[1]
        source = source[: match.start(2)] + body + source[match.end(2) :]

    path.write_text(source)
    print(f"Configured single-instance URL forwarding in {path}")

def configure_windows(path: Path) -> None:
    if not path.is_file():
        raise SystemExit(f"Expected generated Windows runner not found: {path}")
    source = path.read_text()
    include = '#include "app_links/app_links_plugin_c_api.h"'
    if include not in source:
        source = include + "\n" + source

    if "SendAppLinkToInstance()" not in source:
        entry = re.compile(
            r"(int APIENTRY wWinMain\([^)]*\)\s*\{)",
            re.DOTALL,
        )
        match = entry.search(source)
        if not match:
            raise SystemExit("Could not find wWinMain in the generated Windows runner.")
        source = (
            source[: match.end()]
            + "\n  // Snotee bridge: forward an incoming URL to the running instance.\n"
            + "  if (SendAppLinkToInstance()) {\n"
            + "    return EXIT_SUCCESS;\n"
            + "  }\n"
            + source[match.end() :]
        )
    if "EXIT_SUCCESS" in source and "#include <cstdlib>" not in source:
        source = "#include <cstdlib>\n" + source

    path.write_text(source)
    print(f"Configured app_links URL forwarding in {path}")
    path.write_text(source)
    print(f"Configured single-instance URL forwarding in {path}")


def configure_windows(path: Path) -> None:
    if not path.is_file():
        raise SystemExit(f"Expected generated Windows runner not found: {path}")
    source = path.read_text()
    include = '#include "app_links/app_links_plugin_c_api.h"'
    if include not in source:
        source = include + "\n" + source

    if "SendAppLinkToInstance()" not in source:
        entry = re.compile(
            r"(int APIENTRY wWinMain\\([^)]*\\)\\s*\\{)",
            re.DOTALL,
        )
        match = entry.search(source)
        if not match:
            raise SystemExit("Could not find wWinMain in the generated Windows runner.")
        source = (
            source[: match.end()]
            + "\n  // Snotee bridge: forward an incoming URL to the running instance.\n"
            + "  if (SendAppLinkToInstance()) {\n"
            + "    return EXIT_SUCCESS;\n"
            + "  }\n"
            + source[match.end() :]
        )
    if "EXIT_SUCCESS" in source and "#include <cstdlib>" not in source:
        source = "#include <cstdlib>\n" + source

    path.write_text(source)
    print(f"Configured app_links URL forwarding in {path}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--target",
        required=True,
        choices=("android", "ios", "linux", "macos", "web", "windows"),
    )
    args = parser.parse_args()

    if args.target == "android":
        manifest = Path("android/app/src/main/AndroidManifest.xml")
        if not manifest.is_file() or 'android:scheme="snotee"' not in manifest.read_text():
            raise SystemExit("Android manifest is missing the snotee:// intent filter.")
        print("Verified snotee:// intent filter in Android manifest.")
    elif args.target == "ios":
        configure_plist(Path("ios/Runner/Info.plist"), disable_flutter_deep_links=True)
    elif args.target == "macos":
        configure_plist(Path("macos/Runner/Info.plist"))
    elif args.target == "linux":
        configure_linux(Path("linux/runner/my_application.cc"))
    elif args.target == "windows":
        configure_windows(Path("windows/runner/main.cpp"))
    else:
        print("Web does not register custom URL schemes; use the documented browser fallback.")


if __name__ == "__main__":
    main()
