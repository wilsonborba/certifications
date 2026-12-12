#!/usr/bin/env python3
"""Real private session-bus receiver ownership; no desktop or account access."""
import os
from pathlib import Path
import shlex
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class StudyBrokerTest(unittest.TestCase):
    def test_private_bus_forward_replace_and_rollback(self):
        cache = ROOT / '.cache'
        cache.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=cache, prefix='study-broker-') as temporary:
            directory = Path(temporary)
            fixture = directory / 'fixture.cc'
            fixture.write_text(r'''
#include "study_link_broker.h"
#include <cstdio>
#include <cstring>
static void received(const gchar*, gpointer data) {
  puts(static_cast<const char*>(data)); fflush(stdout);
}
int main(int argc, char** argv) {
  if (argc == 3 && strcmp(argv[1], "send") == 0)
    return study_link_forward(argv[2]) == 1 ? 0 : 2;
  auto* broker = study_link_broker_new(received, argv[1]);
  if (broker == nullptr) return 3;
  auto* loop = g_main_loop_new(nullptr, FALSE);
  puts("ready"); fflush(stdout);
  g_main_loop_run(loop);
  study_link_broker_free(broker);
}
''')
            flags = shlex.split(subprocess.check_output(
                ['pkg-config', '--cflags', '--libs', 'gio-2.0'], text=True))
            binary = directory / 'fixture'
            subprocess.run(['g++', '-std=c++14', '-Wall', '-Werror',
                            '-I' + str(ROOT / 'linux/runner'), str(fixture),
                            str(ROOT / 'linux/runner/study_link_broker.cc'),
                            '-o', str(binary), *flags], check=True)
            script = directory / 'test.py'
            script.write_text('''import os, select, subprocess, sys, time
binary = sys.argv[1]
uri = 'asodya-certifications://open/v1/studies/47f185e5-8075-417b-b7e3-a499ac61cfc6'
processes = []
def start(label):
 p = subprocess.Popen([binary, label], stdout=subprocess.PIPE, text=True)
 processes.append(p)
 assert p.stdout.readline().strip() == 'ready'
 time.sleep(.15)
 return p
def send(target):
 subprocess.run([binary, 'send', uri], check=True, timeout=4)
 assert select.select([target.stdout], [], [], 2)[0]
 assert target.stdout.readline().strip() in ('original', 'replacement')
try:
 old = start('original'); send(old)
 # This models updater overlap: both processes stay alive, new owns URI.
 new = start('replacement'); send(new)
 assert old.poll() is None
 # Failed replacement restores queued old owner, without a global config edit.
 new.terminate(); new.wait(timeout=3); time.sleep(.15); send(old)
 new = start('replacement'); send(new)
 old.terminate(); old.wait(timeout=3); send(new)
 for bad in [uri + '?generate=true', uri + '\\n', uri.replace('open/', 'evil/')]:
  assert subprocess.run([binary, 'send', bad], timeout=4).returncode == 2
finally:
 for p in processes:
  if p.poll() is None: p.terminate(); p.wait(timeout=3)
''')
            result = subprocess.run(['dbus-run-session', '--', 'python3',
                                     str(script), str(binary)],
                                    env={**os.environ, 'HOME': str(directory)},
                                    capture_output=True, text=True, timeout=20)
            self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == '__main__':
    unittest.main()
