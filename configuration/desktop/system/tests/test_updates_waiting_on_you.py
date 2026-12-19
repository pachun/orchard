#!/usr/bin/env python3
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

UPDATES_WAITING_ON_YOU = Path(__file__).resolve().parent.parent / "bin" / "updates-waiting-on-you"

FWUPD_UPDATE_SUCCEEDED = 2
FWUPD_UPDATE_NEEDS_A_REBOOT = 4
FWUPD_EXIT_STATUS_WHEN_NOTHING_TO_DO = 2

RESTART = "Restart to install the firmware update"
CONNECT_THE_CHARGER = "Connect the charger, then update again to install the firmware update"


class UpdatesWaitingOnYouTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp(prefix="updates-waiting-on-you-test-"))
        self.addCleanup(shutil.rmtree, self.home)
        self.programs = self.home / ".local/bin"
        self.programs.mkdir(parents=True)
        self.fwupd_reports(updates=None, history=None)

    def write_program(self, name, script):
        program = self.programs / name
        program.write_text("#!/bin/sh\n" + script)
        program.chmod(0o755)

    def fwupd_answer(self, devices):
        if devices is None:
            return f"exit {FWUPD_EXIT_STATUS_WHEN_NOTHING_TO_DO}"
        return f"cat <<'JSON'\n{json.dumps({'Devices': devices})}\nJSON"

    def fwupd_reports(self, updates, history):
        self.write_program(
            "fwupdmgr",
            'case "$1" in\n'
            f"get-updates) {self.fwupd_answer(updates)}\n;;\n"
            f"get-history) {self.fwupd_answer(history)}\n;;\n"
            "esac\n",
        )

    def orchard_installers_wait_for(self, *what_you_have_to_do):
        lines = "".join(f"echo '{line}'\n" for line in what_you_have_to_do)
        self.write_program(
            "update-orchard",
            'case "$1" in\n'
            f"waiting-on-you) {lines};;\n"
            "failed) ;;\n"
            "*) exit 2 ;;\n"
            "esac\n",
        )

    def updates_waiting_on_you(self):
        environment = {
            **os.environ,
            "HOME": str(self.home),
            "PATH": f"{self.programs}:{os.environ['PATH']}",
        }
        finished = subprocess.run(
            ["bash", str(UPDATES_WAITING_ON_YOU)],
            env=environment,
            capture_output=True,
            text=True,
            check=True,
        )
        return finished.stdout.splitlines()

    def test_waits_for_nothing_when_nothing_is_held_back(self):
        self.assertEqual(self.updates_waiting_on_you(), [])

    def test_waits_for_nothing_when_firmware_can_install_on_the_next_update(self):
        self.fwupd_reports(updates=[{"Name": "System Firmware"}], history=None)

        self.assertEqual(self.updates_waiting_on_you(), [])

    def test_asks_for_the_charger_when_firmware_will_not_install_on_battery(self):
        self.fwupd_reports(
            updates=[{"Name": "System Firmware", "Problems": ["require-ac-power"]}],
            history=None,
        )

        self.assertEqual(self.updates_waiting_on_you(), [CONNECT_THE_CHARGER])

    def test_asks_for_a_restart_when_firmware_is_staged(self):
        self.fwupd_reports(
            updates=[{"Name": "System Firmware"}],
            history=[{"Name": "System Firmware", "UpdateState": FWUPD_UPDATE_NEEDS_A_REBOOT}],
        )

        self.assertEqual(self.updates_waiting_on_you(), [RESTART])

    def test_ignores_firmware_updates_that_already_finished(self):
        self.fwupd_reports(
            updates=None,
            history=[{"Name": "System Firmware", "UpdateState": FWUPD_UPDATE_SUCCEEDED}],
        )

        self.assertEqual(self.updates_waiting_on_you(), [])

    def test_passes_on_what_orchard_installers_wait_for(self):
        self.orchard_installers_wait_for("Quit Chromium, then update again")
        self.fwupd_reports(
            updates=[{"Name": "System Firmware", "Problems": ["require-ac-power"]}],
            history=None,
        )

        self.assertEqual(
            self.updates_waiting_on_you(),
            ["Quit Chromium, then update again", CONNECT_THE_CHARGER],
        )


if __name__ == "__main__":
    unittest.main()
