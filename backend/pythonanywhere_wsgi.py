"""
PythonAnywhere WSGI configuration for FindU backend.
Username: findu803
"""

import os
import sys
from pathlib import Path

# ── Project path ──────────────────────────────────────────────────────────────
path = '/home/findu803/findu/backend'
if path not in sys.path:
    sys.path.insert(0, path)

# ── Load .env file ────────────────────────────────────────────────────────────
env_file = Path(path) / '.env'
if env_file.exists():
    for line in env_file.read_text().splitlines():
        line = line.strip()
        if line and not line.startswith('#') and '=' in line:
            key, _, val = line.partition('=')
            os.environ.setdefault(key.strip(), val.strip())

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'findu_backend.settings')

# ── WSGI application ──────────────────────────────────────────────────────────
from django.core.wsgi import get_wsgi_application  # noqa: E402
application = get_wsgi_application()
