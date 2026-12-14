#!/usr/bin/env python3
"""Build the standalone Agentfly macOS app."""
import argparse
from pathlib import Path
import platform
import plistlib
import shutil
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app', type=Path, default=Path(__file__).resolve().parents[1] / 'build/Agentfly.app')
    parser.add_argument('--universal', action='store_true', help='Build one app for Apple Silicon and Intel')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    source = root / 'Sources'
    destination = args.app.expanduser().resolve()
    bundle_id = 'com.amitsheffer.agentfly'
    with tempfile.TemporaryDirectory(prefix='agentfly-build-') as temporary:
        build = Path(temporary)
        app = build / 'Agentfly.app'
        executable = app / 'Contents/MacOS/Agentfly'
        executable.parent.mkdir(parents=True)
        resources = app / 'Contents/Resources'
        resources.mkdir(parents=True)
        shutil.copy2(root / 'Assets/AppIcon.icns', resources / 'AppIcon.icns')
        architectures = ['arm64', 'x86_64'] if args.universal else [platform.machine()]
        binaries = []
        for architecture in architectures:
            binary = build / ('Agentfly-' + architecture)
            subprocess.run([
                '/usr/bin/xcrun', 'swiftc', '-swift-version', '5', '-O',
                '-target', architecture + '-apple-macosx13.0',
                '-module-cache-path', str(build / 'module-cache' / architecture),
                *(str(source / name) for name in ('AppLanguage.swift', 'CodexMonitor.swift', 'AgentControl.swift', 'AgentUpdates.swift', 'StatusToasts.swift', 'AgentPanel.swift', 'ToastPresenter.swift', 'AgentApp.swift')),
                '-lsqlite3', '-framework', 'UserNotifications', '-o', str(binary),
            ], check=True)
            binaries.append(binary)
        if len(binaries) == 1:
            shutil.copy2(binaries[0], executable)
        else:
            subprocess.run(['/usr/bin/lipo', '-create', *(str(path) for path in binaries), '-output', str(executable)], check=True)
        info = {
            'CFBundleIdentifier': bundle_id,
            'CFBundleName': 'Agentfly',
            'CFBundleDisplayName': 'Agentfly',
            'CFBundleExecutable': 'Agentfly',
            'CFBundleIconFile': 'AppIcon',
            'CFBundlePackageType': 'APPL',
            'CFBundleShortVersionString': '1.4.0',
            'CFBundleVersion': '12',
            'LSMinimumSystemVersion': '13.0',
            'LSUIElement': True,
            'NSHighResolutionCapable': True,
        }
        with (app / 'Contents/Info.plist').open('wb') as file:
            plistlib.dump(info, file)
        subprocess.run(['/usr/bin/codesign', '--force', '--sign', '-', str(app)], check=True)
        destination.parent.mkdir(parents=True, exist_ok=True)
        if destination.exists(): shutil.rmtree(destination)
        shutil.copytree(app, destination)
    print('App:', destination)


if __name__ == '__main__':
    main()
