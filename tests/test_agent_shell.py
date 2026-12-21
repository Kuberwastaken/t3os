"""Exercise both agent startup paths with a fake space and an X socket."""
import json
import socket
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "stick/root"
HOOK = "/usr/local/lib/t3os/agent-shell.sh"


class AgentShellTests(unittest.TestCase):
    def test_shell_follows_screen_without_replacing_user_environment(self):
        settings = json.loads((ROOT / "etc/claude-code/managed-settings.json").read_text())
        self.assertNotIn("CLAUDE_ENV_FILE", settings["env"])
        with tempfile.TemporaryDirectory() as tmp, socket.socket(socket.AF_UNIX) as x:
            base = Path(tmp)
            hook = base / "agent-shell.sh"
            hook.write_text((ROOT / HOOK[1:]).read_text().replace("/tmp/", tmp + "/"))
            mapping = base / "t3os-spaces/by-key/session"
            mapping.parent.mkdir(parents=True)
            sock = base / ".X11-unix/X101"
            sock.parent.mkdir()
            x.bind(str(sock))

            # Claude runs SessionStart with a per-hook file. Test the file alone,
            # without BASH_ENV, alongside a user's own env file.
            session = base / "session-env/session/sessionstart-hook-0.sh"
            session.parent.mkdir(parents=True)
            command = settings["hooks"]["SessionStart"][0]["hooks"][0]["command"]
            subprocess.run(["sh", "-c", command.replace(HOOK, str(hook))],
                           env={"CLAUDE_ENV_FILE": str(session)}, check=True)
            user_env = base / "env.sh"
            user_env.write_text("export PNPM_HOME=mine\n")

            def display(**env):
                # Codex gives its shells /dev/null. Bash skips BASH_ENV on a socket.
                return subprocess.check_output(
                    ["bash", "-eu", "-c", """
                    if [[ -n ${CLAUDE_CODE_SESSION_ID:-} ]]; then
                        . "$CLAUDE_ENV_FILE"
                        . "$SESSION"
                        test "$PNPM_HOME" = mine
                    fi
                    echo "${DISPLAY-unset}"
                    """], text=True, stdin=subprocess.DEVNULL, env={"DISPLAY": ":99", **env}).strip()

            claude = dict(CLAUDE_CODE_SESSION_ID="session", CLAUDE_ENV_FILE=str(user_env), SESSION=str(session))
            codex = dict(CODEX_THREAD_ID="session", BASH_ENV=str(hook))
            for env in (claude, codex):
                self.assertEqual(display(**env), "unset")
                mapping.write_text(":101\n")
                self.assertEqual(display(**env), ":101")
                self.assertEqual(display(DISPLAY=":380", **env), ":380")
                mapping.write_text(":102\n")  # no X socket
                self.assertEqual(display(**env), "unset")
                mapping.unlink()
            self.assertEqual(display(BASH_ENV=str(hook)), ":99")
