#!/usr/bin/env python3
"""Local NEXUS server and opt-in Apple Notes bridge for macOS."""

from __future__ import annotations

import html
import html.parser
import json
import os
import subprocess
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit


APP_DIR = Path(__file__).resolve().parent
WEB_DIR = Path(os.environ.get("NEXUS_WEB_ROOT", str(APP_DIR))).expanduser().resolve()
HOST = "127.0.0.1"
PORT = 8765
MAX_REQUEST_BYTES = 25 * 1024 * 1024
ALLOWED_ORIGINS = {f"http://localhost:{PORT}", f"http://127.0.0.1:{PORT}"}

LIST_NOTES_SCRIPT = r'''
on jsonString(theText)
	set quoteChar to (ASCII character 34)
	set slashChar to (ASCII character 92)
	set escapedText to theText as text
	set AppleScript's text item delimiters to slashChar
	set parts to text items of escapedText
	set AppleScript's text item delimiters to slashChar & slashChar
	set escapedText to parts as text
	set AppleScript's text item delimiters to quoteChar
	set parts to text items of escapedText
	set AppleScript's text item delimiters to slashChar & quoteChar
	set escapedText to parts as text
	set tabChar to (ASCII character 9)
	set AppleScript's text item delimiters to tabChar
	set parts to text items of escapedText
	set AppleScript's text item delimiters to slashChar & "t"
	set escapedText to parts as text
	set AppleScript's text item delimiters to (ASCII character 13)
	set parts to text items of escapedText
	set AppleScript's text item delimiters to slashChar & "r"
	set escapedText to parts as text
	set AppleScript's text item delimiters to (ASCII character 10)
	set parts to text items of escapedText
	set AppleScript's text item delimiters to slashChar & "n"
	set escapedText to parts as text
	set AppleScript's text item delimiters to ""
	return quoteChar & escapedText & quoteChar
end jsonString

on run
	tell application "Notes"
		set outputText to "["
		set isFirst to true
		repeat with currentAccount in accounts
			repeat with currentFolder in folders of currentAccount
				repeat with currentNote in notes of currentFolder
					if isFirst is false then set outputText to outputText & ","
					set isFirst to false
					set noteId to id of currentNote as text
					set noteName to name of currentNote as text
					set noteBody to body of currentNote as text
					set outputText to outputText & "{\"id\":" & my jsonString(noteId) & ",\"title\":" & my jsonString(noteName) & ",\"body\":" & my jsonString(noteBody) & "}"
				end repeat
			end repeat
		end repeat
		return outputText & "]"
	end tell
end run
'''

UPSERT_NOTE_SCRIPT = r'''
on run argv
	set targetId to item 1 of argv
	set targetName to item 2 of argv
	set targetBody to item 3 of argv
	tell application "Notes"
		set matchedNote to missing value
		if targetId is not "" then
			repeat with currentAccount in accounts
				repeat with currentFolder in folders of currentAccount
					repeat with currentNote in notes of currentFolder
						if (id of currentNote as text) is targetId then
							set matchedNote to currentNote
							exit repeat
						end if
					end repeat
					if matchedNote is not missing value then exit repeat
				end repeat
				if matchedNote is not missing value then exit repeat
			end repeat
		end if

		if matchedNote is missing value then
			if (count of accounts) is 0 then error "Apple Notes no tiene ninguna cuenta disponible."
			set targetFolder to first folder of first account
			set matchedNote to make new note at targetFolder with properties {name:targetName, body:targetBody}
		else
			set name of matchedNote to targetName
			set body of matchedNote to targetBody
		end if
		return id of matchedNote as text
	end tell
end run
'''

DELETE_NOTE_SCRIPT = r'''
on run argv
	set targetId to item 1 of argv
	tell application "Notes"
		set matchedNote to missing value
		set accountList to get accounts
		repeat with accountIndex from 1 to count of accountList
			set currentAccount to item accountIndex of accountList
			set folderList to get folders of currentAccount
			repeat with folderIndex from 1 to count of folderList
				set currentFolder to item folderIndex of folderList
				set noteList to get notes of currentFolder
				repeat with noteIndex from 1 to count of noteList
					set currentNote to item noteIndex of noteList
					if (id of currentNote as text) is targetId then
						set matchedNote to currentNote
						exit repeat
					end if
				end repeat
				if matchedNote is not missing value then exit repeat
			end repeat
			if matchedNote is not missing value then exit repeat
		end repeat
		if matchedNote is not missing value then
			delete matchedNote
			return "true"
		end if
		return "false"
	end tell
end run
'''


class NoteBodyParser(html.parser.HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.parts: list[str] = []

    def handle_starttag(self, tag: str, _attrs: list[tuple[str, str | None]]) -> None:
        if tag.lower() in {"br", "div", "p", "li"}:
            self.parts.append("\n")

    def handle_endtag(self, tag: str) -> None:
        if tag.lower() in {"div", "p", "li"}:
            self.parts.append("\n")

    def handle_data(self, data: str) -> None:
        self.parts.append(data)


def apple_script(script: str, *arguments: str) -> str:
    completed = subprocess.run(
        ["osascript", "-e", script, *arguments],
        check=False,
        capture_output=True,
        text=True,
        timeout=90,
    )
    if completed.returncode != 0:
        message = completed.stderr.strip() or "No se pudo comunicar con Apple Notes."
        raise RuntimeError(message[-2000:])
    return completed.stdout.strip()


def plain_note_body(body: str) -> str:
    parser = NoteBodyParser()
    parser.feed(body)
    text = html.unescape("".join(parser.parts))
    return "\n".join(line.strip() for line in text.replace("\r", "\n").split("\n")).strip()


class NexusHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args: object, **kwargs: object) -> None:
        super().__init__(*args, directory=str(WEB_DIR), **kwargs)

    def end_headers(self) -> None:
        self.send_header("X-Content-Type-Options", "nosniff")
        super().end_headers()

    def _send_json(self, status: int, payload: object) -> None:
        encoded = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(encoded)))
        self.end_headers()
        self.wfile.write(encoded)

    def _authorize_api(self) -> bool:
        host = self.headers.get("Host", "")
        origin = self.headers.get("Origin", "")
        if host not in {f"localhost:{PORT}", f"127.0.0.1:{PORT}"}:
            self._send_json(403, {"error": "El puente local solo acepta conexiones de NEXUS."})
            return False
        if not origin and self.command == "GET":
            fetch_site = self.headers.get("Sec-Fetch-Site", "")
            if fetch_site in {"", "same-origin"}:
                return True
        if origin not in ALLOWED_ORIGINS:
            self._send_json(403, {"error": "La solicitud debe proceder de esta misma aplicación local."})
            return False
        return True

    def _read_json(self) -> dict[str, object] | None:
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self._send_json(400, {"error": "El tamaño de la solicitud no es válido."})
            return None
        if length < 0 or length > MAX_REQUEST_BYTES:
            self._send_json(413, {"error": "El contenido supera el límite de 25 MB."})
            return None
        try:
            payload = json.loads(self.rfile.read(length))
        except (json.JSONDecodeError, UnicodeDecodeError):
            self._send_json(400, {"error": "El cuerpo de la solicitud debe ser JSON válido."})
            return None
        if not isinstance(payload, dict):
            self._send_json(400, {"error": "El cuerpo de la solicitud debe ser un objeto JSON."})
            return None
        return payload

    def do_GET(self) -> None:
        path = urlsplit(self.path).path
        if not path.startswith("/api/"):
            super().do_GET()
            return
        if not self._authorize_api():
            return
        if path == "/api/health":
            self._send_json(200, {"ok": True, "appleNotes": sys.platform == "darwin"})
            return
        if path != "/api/apple-notes":
            self._send_json(404, {"error": "No existe ese endpoint."})
            return
        if sys.platform != "darwin":
            self._send_json(501, {"error": "La conexión con Apple Notes solo funciona en macOS."})
            return
        try:
            output = apple_script(LIST_NOTES_SCRIPT)
            records = json.loads(output)
            if not isinstance(records, list):
                raise ValueError("Apple Notes devolvió una respuesta no válida.")
            notes = [
                {
                    "id": str(record["id"]),
                    "title": str(record.get("title", "")),
                    "body": plain_note_body(str(record.get("body", ""))),
                }
                for record in records
                if isinstance(record, dict) and record.get("id")
            ]
            self._send_json(200, {"notes": notes})
        except (OSError, subprocess.SubprocessError, RuntimeError, ValueError, KeyError) as error:
            self._send_json(502, {"error": f"No se pudieron leer las notas de Apple Notes: {error}"})

    def do_POST(self) -> None:
        path = urlsplit(self.path).path
        if not path.startswith("/api/"):
            self._send_json(404, {"error": "No existe ese endpoint."})
            return
        if not self._authorize_api():
            return
        if path not in {"/api/apple-notes/upsert", "/api/apple-notes/delete"}:
            self._send_json(404, {"error": "No existe ese endpoint."})
            return
        if sys.platform != "darwin":
            self._send_json(501, {"error": "La conexión con Apple Notes solo funciona en macOS."})
            return

        payload = self._read_json()
        if payload is None:
            return
        if path == "/api/apple-notes/delete":
            note_id = payload.get("id")
            if not isinstance(note_id, str) or not note_id or len(note_id) > 1000:
                self._send_json(400, {"error": "El identificador de la nota no es válido."})
                return
            try:
                result = apple_script(DELETE_NOTE_SCRIPT, note_id)
                if result not in {"true", "false"}:
                    raise RuntimeError("Apple Notes no confirmó la eliminación de la nota.")
                self._send_json(200, {"ok": True, "deleted": result == "true"})
            except (OSError, subprocess.SubprocessError, RuntimeError) as error:
                self._send_json(502, {"error": f"No se pudo eliminar la nota de Apple Notes: {error}"})
            return

        title = payload.get("title")
        body = payload.get("body")
        note_id = payload.get("id", "")
        if not isinstance(title, str) or not title.strip() or not isinstance(body, str):
            self._send_json(400, {"error": "La nota necesita un título y contenido de texto."})
            return
        if not isinstance(note_id, str) or len(title) > 1000 or len(body) > 1_000_000:
            self._send_json(400, {"error": "El título o el contenido de la nota no es válido."})
            return

        safe_body = html.escape(body, quote=False).replace("\r\n", "\n").replace("\r", "\n").replace("\n", "<br>")
        apple_body = f"<div>{safe_body}</div>"
        try:
            saved_id = apple_script(UPSERT_NOTE_SCRIPT, note_id, title, apple_body)
            if not saved_id:
                raise RuntimeError("Apple Notes no confirmó el guardado de la nota.")
            self._send_json(200, {"id": saved_id, "title": title, "body": body})
        except (OSError, subprocess.SubprocessError, RuntimeError) as error:
            self._send_json(502, {"error": f"No se pudo guardar la nota en Apple Notes: {error}"})

    def log_message(self, message_format: str, *args: object) -> None:
        sys.stderr.write(f"NEXUS: {self.address_string()} {message_format % args}\n")


def main() -> None:
    try:
        server = ThreadingHTTPServer((HOST, PORT), NexusHandler)
    except OSError as error:
        print(f"No se pudo abrir el servidor local en el puerto {PORT}: {error}", file=sys.stderr)
        raise SystemExit(1) from error
    server.daemon_threads = True
    print(f"NEXUS está disponible en http://localhost:{PORT}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nCerrando NEXUS.")
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
