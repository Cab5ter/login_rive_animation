#!/usr/bin/env python3
"""Prepare the selected AVD before VS Code lets Flutter install the app."""

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time


def run_adb(adb, env, *args):
    try:
        return subprocess.run(
            [adb, *args], env=env, capture_output=True, text=True,
            errors="replace", timeout=8,
        )
    except subprocess.TimeoutExpired:
        return None


def find_emulator(adb, env, name):
    devices = run_adb(adb, env, "devices")
    if devices is None or devices.returncode:
        return None
    for line in devices.stdout.splitlines():
        fields = line.split()
        if len(fields) < 2 or not fields[0].startswith("emulator-"):
            continue
        serial, state = fields[:2]
        avd = run_adb(adb, env, "-s", serial, "emu", "avd", "name")
        if avd and avd.returncode == 0 and name in avd.stdout.splitlines():
            return serial, state
    return None


def sdk_command(env, relative, fallback):
    sdk = env.get("ANDROID_SDK_ROOT") or env.get("ANDROID_HOME")
    if sdk:
        candidate = Path(sdk) / relative
        if candidate.is_file():
            return str(candidate)
    command = shutil.which(fallback, path=env.get("PATH"))
    if not command:
        raise RuntimeError(f"No se encontró {fallback}. Revisa el SDK de Android.")
    return command


def prepare(name, timeout):
    project = Path(__file__).resolve().parent.parent
    settings = json.loads((project / ".vscode/settings.json").read_text())
    env = os.environ.copy()
    for key, value in settings.get("dart.env", {}).items():
        if isinstance(value, str):
            env[key] = value.replace("${workspaceFolder}", str(project))
    env.setdefault("QT_QPA_PLATFORM", "xcb")
    adb = sdk_command(env, "platform-tools/adb", "adb")
    server = run_adb(adb, env, "start-server")
    if server is None or server.returncode:
        detail = server.stderr.strip() if server else "ADB no respondió."
        raise RuntimeError(f"No se pudo iniciar ADB: {detail}")

    deadline = time.monotonic() + timeout
    device = find_emulator(adb, env, name)
    process = None
    log = project / ".dart_tool/android-emulator.log"
    if device is None:
        emulator = sdk_command(env, "emulator/emulator", "emulator")
        log.parent.mkdir(parents=True, exist_ok=True)
        print(f"Abriendo el emulador {name}...", flush=True)
        with log.open("w") as output:
            process = subprocess.Popen(
                [emulator, "-avd", name], env=env, cwd=project,
                stdout=output, stderr=subprocess.STDOUT, start_new_session=True,
            )

    last_status = None
    while time.monotonic() < deadline:
        device = find_emulator(adb, env, name)
        status = f"Esperando la conexión de {name} con ADB..."
        if device:
            serial, state = device
            status = f"Esperando a que Android termine de arrancar ({serial})..."
            if state == "device":
                boot = run_adb(adb, env, "-s", serial, "shell", "getprop",
                               "sys.boot_completed")
                if boot and boot.returncode == 0 and boot.stdout.strip() == "1":
                    status = "Esperando al administrador de paquetes de Android..."
                    packages = run_adb(adb, env, "-s", serial, "shell", "cmd",
                                       "package", "path", "android")
                    if (packages and packages.returncode == 0
                            and any(line.startswith("package:")
                                    for line in packages.stdout.splitlines())):
                        print(f"Android listo ({serial}). Iniciando el login con Flutter.",
                              flush=True)
                        return
        if process is not None and process.poll() not in (None, 0):
            detail = "\n".join(log.read_text(errors="replace").splitlines()[-15:])
            raise RuntimeError(f"El emulador se cerró antes de arrancar.\n{detail}")
        if status != last_status:
            print(status, flush=True)
            last_status = status
        time.sleep(min(2, max(0, deadline - time.monotonic())))

    raise RuntimeError(
        f"Android no estuvo listo después de {timeout:g} segundos. "
        f"Último estado: {last_status} "
        "Espera a que el emulador termine de arrancar y vuelve a pulsar F5."
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("emulator", nargs="?", default="Contador_Leonardo")
    parser.add_argument("--timeout", type=float, default=300)
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error("--timeout debe ser mayor que cero")
    try:
        prepare(args.emulator, args.timeout)
    except (RuntimeError, OSError, ValueError) as error:
        print(f"Error preparando Android: {error}", file=sys.stderr, flush=True)
        return 1
    except KeyboardInterrupt:
        return 130
    return 0


if __name__ == "__main__":
    sys.exit(main())
