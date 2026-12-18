"""Exercise the real multipart builder and transaction against loopback only."""
import argparse
import hashlib
import http.server
import json
import os
import subprocess
import threading
from email.parser import BytesParser
from email.policy import default
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--package', required=True)
parser.add_argument('--sha256', required=True)
args = parser.parse_args()
package = Path(args.package).resolve(strict=True)
expected = args.sha256.lower()
assert hashlib.sha256(package.read_bytes()).hexdigest() == expected
received = []

class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        try:
            if self.path != '/fake-wago':
                raise ValueError('unexpected path')
            content_type = self.headers['Content-Type']
            raw = self.rfile.read(int(self.headers['Content-Length']))
            message = BytesParser(policy=default).parsebytes(
                b'Content-Type: ' + content_type.encode('ascii') + b'\r\nMIME-Version: 1.0\r\n\r\n' + raw)
            parts = {p.get_param('name', header='content-disposition'): p for p in message.iter_parts()}
            if set(parts) != {'metadata', 'file'}:
                raise ValueError('wrong multipart fields')
            meta = json.loads(parts['metadata'].get_payload(decode=True))
            file_bytes = parts['file'].get_payload(decode=True)
            if meta != {'label': 'local-rehearsal', 'stability': 'alpha', 'changelog': 'local only', 'supported_mop_patches': ['5.5.4']}:
                raise ValueError('wrong metadata')
            if hashlib.sha256(file_bytes).hexdigest() != expected:
                raise ValueError('wrong ZIP bytes')
            received.append(True)
            self.send_response(201)
        except Exception as exc:
            received.append(str(exc))
            self.send_response(400)
        self.end_headers()
        self.wfile.write(b'local simulation')
    def log_message(self, *args):
        pass

server = http.server.HTTPServer(('127.0.0.1', 0), Handler)
thread = threading.Thread(target=server.handle_request, daemon=True)
thread.start()
env = os.environ.copy()
env['REHEARSAL_PACKAGE'] = str(package)
env['REHEARSAL_PORT'] = str(server.server_port)
script = r'''
$ErrorActionPreference='Stop'
. ./Tools/WagoReleaseGuard.ps1
$ref='refs/tags/wago-reservations/' + ('a'*64)
$check={ }
$reserve={ $ref }
$send={
  $metadata=[ordered]@{label='local-rehearsal';stability='alpha';changelog='local only';supported_mop_patches=@('5.5.4')}
  $form=New-WagoMultipartContent $env:REHEARSAL_PACKAGE $metadata
  $client=[Net.Http.HttpClient]::new()
  try {
    $response=$client.PostAsync("http://127.0.0.1:$($env:REHEARSAL_PORT)/fake-wago",$form).GetAwaiter().GetResult()
    try { return [int]$response.StatusCode } finally { $response.Dispose() }
  } finally { $form.Dispose(); $client.Dispose() }
}
Invoke-WagoReleaseTransaction $check $check $reserve $send
'''
result = subprocess.run(['pwsh', '-NoProfile', '-NonInteractive', '-Command', script], env=env, timeout=60)
thread.join(timeout=5)
server.server_close()
if result.returncode or received != [True]:
    raise SystemExit(f'loopback rehearsal failed: process={result.returncode}, server={received!r}')
print(f'PASS: loopback HTTP multipart received the exact ZIP SHA256 {expected}; no Wago request was made.')
