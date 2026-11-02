"""Run an unchanged checkout of the team server with a NEW local SQLite DB.

Only a loopback listener is opened. Test-only request creation and shutdown
routes are added in memory; never deploy this runner to the personal server.
"""
import argparse
import json
import os
from pathlib import Path
import secrets
import socket
import sys
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('--server-root', type=Path, required=True)
parser.add_argument('--work-dir', type=Path, required=True)
parser.add_argument('--config-out', type=Path, required=True)
args = parser.parse_args()
source = args.server_root.resolve() / 'server'
if not (source / 'app' / 'main.py').is_file():
    raise SystemExit('Expected a checkout of temi-app-server')
args.work_dir.mkdir(parents=True, exist_ok=True)
data_dir = Path(tempfile.mkdtemp(prefix='temi-probe-', dir=args.work_dir)).resolve()
db = data_dir / 'isolated.sqlite'
if db.exists():
    raise SystemExit('Refusing to reuse a database')
os.environ['DATABASE_URL'] = f'sqlite+aiosqlite:///{db.as_posix()}'
os.environ['JWT_SECRET'] = secrets.token_hex(32)
os.environ['TEMI_TOKEN'] = secrets.token_hex(32)
os.environ['PI_TOKEN'] = secrets.token_hex(32)
os.environ['TIMEZONE'] = 'Asia/Seoul'
sys.path.insert(0, str(source))

import uvicorn
from fastapi import Header, HTTPException
from pydantic import BaseModel
from sqlalchemy import select
from app.main import app
from app.agent import agent
from app.db import SessionLocal
from app.models import AgentRequest, Role, RequestKind, Priority

key = secrets.token_hex(24)

class RequestInput(BaseModel):
    resident_id: int
    role: str

def authorize(value: str):
    if not secrets.compare_digest(value, key):
        raise HTTPException(403)

@app.post('/__probe/create', include_in_schema=False)
async def create(body: RequestInput, x_probe_key: str = Header()):
    authorize(x_probe_key)
    if body.resident_id not in (1, 2) or body.role not in ('guardian', 'staff'):
        raise HTTPException(422)
    marker = '[isolated integration] ' + secrets.token_hex(8)
    role = Role(body.role)
    await agent._create_request(
        body.resident_id, role,
        RequestKind.QUESTION if role == Role.GUARDIAN else RequestKind.CHECK,
        Priority.NORMAL, 'app_integration_probe', marker,
        options=['예', '아니요'] if role == Role.GUARDIAN else [],
    )
    async with SessionLocal() as session:
        request = await session.scalar(select(AgentRequest).where(AgentRequest.text == marker))
        return {'id': request.id}

@app.post('/__probe/stop', include_in_schema=False)
async def stop(x_probe_key: str = Header()):
    authorize(x_probe_key)
    server.should_exit = True
    return {'ok': True}

listener = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
listener.bind(('127.0.0.1', 0))
listener.listen(128)
port = listener.getsockname()[1]
args.config_out.write_text(json.dumps({'base_url': f'http://127.0.0.1:{port}/api', 'key': key}), encoding='utf-8')
server = uvicorn.Server(uvicorn.Config(app, log_level='warning', access_log=False))
server.run(sockets=[listener])
