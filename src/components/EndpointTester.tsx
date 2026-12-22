import { FormEvent, useState } from 'react';
import { Play, Plus, RefreshCw } from 'lucide-react';

export interface BirthdayItem {
  id: number;
  name: string;
  date: string;
  note: string | null;
}

export interface TransferResponse {
  status: string;
  data: string;
  processed: string;
  length: number;
  timestamp: string;
}

interface EndpointTesterProps {
  baseUrl: string;
  birthdays: BirthdayItem[];
  onLocalAddBirthday: (name: string, date: string, note: string | null) => BirthdayItem;
  onRemoteBirthdaysLoaded: (items: BirthdayItem[]) => void;
  focusSection: string | null;
}

function normalizeBaseUrl(raw: string): { ok: true; url: string } | { ok: false; error: string } {
  const trimmed = raw.trim();
  if (!trimmed) {
    return { ok: true, url: '' };
  }
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
      return { ok: false, error: 'Base URL must start with http:// or https://' };
    }
    return { ok: true, url: trimmed.replace(/\/+$/, '') };
  } catch {
    return { ok: false, error: 'Enter a valid server URL (for example https://your-app.onrender.com).' };
  }
}

export function EndpointTester({
  baseUrl,
  birthdays,
  onLocalAddBirthday,
  onRemoteBirthdaysLoaded,
  focusSection,
}: EndpointTesterProps) {
  const [transferInput, setTransferInput] = useState('Hello from Flutter');
  const [nameInput, setNameInput] = useState('');
  const [dateInput, setDateInput] = useState('');
  const [noteInput, setNoteInput] = useState('');

  const [rootResponse, setRootResponse] = useState<string | null>(null);
  const [transferResponse, setTransferResponse] = useState<string | null>(null);
  const [birthdaysResponse, setBirthdaysResponse] = useState<string | null>(null);

  const [loadingKey, setLoadingKey] = useState<string | null>(null);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const parsedBase = normalizeBaseUrl(baseUrl);
  const isLive = parsedBase.ok && parsedBase.url.length > 0;

  const handleGetRoot = async () => {
    setErrorMsg(null);
    if (!parsedBase.ok) {
      setErrorMsg(parsedBase.error);
      return;
    }

    setLoadingKey('root');
    try {
      if (isLive) {
        const res = await fetch(`${parsedBase.url}/`);
        const json = await res.json();
        if (!res.ok) {
          setErrorMsg(`GET / returned HTTP ${res.status}`);
        }
        setRootResponse(JSON.stringify(json, null, 2));
      } else {
        setRootResponse(
          JSON.stringify(
            {
              status: 'online',
              app: 'Birthday Reminder App',
              creator: 'Sahil Kurre',
            },
            null,
            2,
          ),
        );
      }
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Request to GET / failed.');
    } finally {
      setLoadingKey(null);
    }
  };

  const handleTransfer = async (event: FormEvent) => {
    event.preventDefault();
    setErrorMsg(null);
    if (!parsedBase.ok) {
      setErrorMsg(parsedBase.error);
      return;
    }

    setLoadingKey('transfer');
    try {
      if (isLive) {
        const res = await fetch(`${parsedBase.url}/api/transfer`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ data: transferInput }),
        });
        const json = await res.json();
        if (!res.ok) {
          setErrorMsg(
            res.status === 401
              ? 'HTTP 401 — Render has SYNC_API_KEY enabled. Send X-Sync-Key from Flutter or curl.'
              : `POST /api/transfer returned HTTP ${res.status}`,
          );
        }
        setTransferResponse(JSON.stringify(json, null, 2));
      } else {
        const processed = transferInput.trim();
        const payload: TransferResponse = {
          status: 'processed',
          data: transferInput,
          processed,
          length: processed.length,
          timestamp: new Date().toISOString(),
        };
        setTransferResponse(JSON.stringify(payload, null, 2));
      }
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Request to POST /api/transfer failed.');
    } finally {
      setLoadingKey(null);
    }
  };

  const handleGetBirthdays = async () => {
    setErrorMsg(null);
    if (!parsedBase.ok) {
      setErrorMsg(parsedBase.error);
      return;
    }

    setLoadingKey('get-birthdays');
    try {
      if (isLive) {
        const res = await fetch(`${parsedBase.url}/api/birthdays`);
        const json = await res.json();
        if (!res.ok) {
          setErrorMsg(
            res.status === 401
              ? 'HTTP 401 — Render has SYNC_API_KEY enabled. Send X-Sync-Key from Flutter or curl.'
              : `GET /api/birthdays returned HTTP ${res.status}`,
          );
        } else if (Array.isArray(json)) {
          onRemoteBirthdaysLoaded(json as BirthdayItem[]);
        }
        setBirthdaysResponse(JSON.stringify(json, null, 2));
      } else {
        setBirthdaysResponse(JSON.stringify(birthdays, null, 2));
      }
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Request to GET /api/birthdays failed.');
    } finally {
      setLoadingKey(null);
    }
  };

  const handleAddBirthday = async (event: FormEvent) => {
    event.preventDefault();
    setErrorMsg(null);
    if (!parsedBase.ok) {
      setErrorMsg(parsedBase.error);
      return;
    }

    const cleanName = nameInput.trim();
    const cleanDate = dateInput.trim();
    const cleanNote = noteInput.trim() || null;

    if (!cleanName || !cleanDate) {
      setErrorMsg('Both name and date are required.');
      return;
    }

    setLoadingKey('add-birthday');
    try {
      if (isLive) {
        const res = await fetch(`${parsedBase.url}/api/birthdays`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            name: cleanName,
            date: cleanDate,
            note: cleanNote,
          }),
        });
        const json = await res.json();
        if (!res.ok) {
          setErrorMsg(
            res.status === 401
              ? 'HTTP 401 — Render has SYNC_API_KEY enabled. Send X-Sync-Key from Flutter or curl.'
              : `POST /api/birthdays returned HTTP ${res.status}`,
          );
          setBirthdaysResponse(JSON.stringify(json, null, 2));
          return;
        }
        setBirthdaysResponse(JSON.stringify(json, null, 2));
        setNameInput('');
        setDateInput('');
        setNoteInput('');
        await handleGetBirthdays();
      } else {
        const created = onLocalAddBirthday(cleanName, cleanDate, cleanNote);
        setBirthdaysResponse(JSON.stringify(created, null, 2));
        setNameInput('');
        setDateInput('');
        setNoteInput('');
      }
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Request to POST /api/birthdays failed.');
    } finally {
      setLoadingKey(null);
    }
  };

  return (
    <div className="space-y-6">
      {errorMsg && (
        <div
          role="alert"
          className="px-4 py-3 text-sm text-red-800 bg-red-50 border border-red-200 rounded-lg"
        >
          {errorMsg}
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 items-stretch">
        <section className="border border-slate-200 bg-white rounded-lg p-6 flex flex-col justify-between gap-4">
          <div className="space-y-3">
            <div className="flex items-center justify-between gap-4">
              <div className="flex items-center gap-2.5 font-mono text-sm">
                <span className="font-semibold text-emerald-700">GET</span>
                <span className="text-slate-900 font-medium">/</span>
              </div>
              <button
                type="button"
                onClick={handleGetRoot}
                disabled={loadingKey === 'root'}
                className="inline-flex items-center gap-1.5 px-3.5 py-2 text-xs font-medium text-white bg-slate-900 rounded-md hover:bg-slate-800 disabled:opacity-50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900 focus-visible:ring-offset-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                <Play className="w-3.5 h-3.5" />
                <span>{loadingKey === 'root' ? 'Sending...' : 'Send Request'}</span>
              </button>
            </div>
            <p className="text-sm text-slate-600 leading-relaxed">
              Returns the service status, app name, and creator metadata for quick health checks from Render or Flutter.
            </p>
          </div>
          <pre className="p-3.5 bg-slate-50 border border-slate-200 rounded-md font-mono text-xs text-slate-800 overflow-x-auto tabular-nums min-h-[92px]">
            {rootResponse ?? 'Click "Send Request" to inspect the response payload.'}
          </pre>
        </section>

        <section className="border border-slate-200 bg-white rounded-lg p-6 flex flex-col justify-between gap-4">
          <form onSubmit={handleTransfer} className="space-y-4">
            <div className="flex items-center justify-between gap-4">
              <div className="flex items-center gap-2.5 font-mono text-sm">
                <span className="font-semibold text-sky-700">POST</span>
                <span className="text-slate-900 font-medium">/api/transfer</span>
              </div>
              <button
                type="submit"
                disabled={loadingKey === 'transfer'}
                className="inline-flex items-center gap-1.5 px-3.5 py-2 text-xs font-medium text-white bg-slate-900 rounded-md hover:bg-slate-800 disabled:opacity-50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900 focus-visible:ring-offset-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                <Play className="w-3.5 h-3.5" />
                <span>{loadingKey === 'transfer' ? 'Sending...' : 'Send Payload'}</span>
              </button>
            </div>
            <div className="space-y-1.5">
              <label htmlFor="transfer-data" className="block text-xs font-medium text-slate-700">
                data (string)
              </label>
              <input
                id="transfer-data"
                type="text"
                value={transferInput}
                onChange={(e) => setTransferInput(e.target.value)}
                placeholder="Enter string payload"
                className="w-full px-3 py-2 text-sm font-mono text-slate-900 bg-white border border-slate-300 rounded-md focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900"
              />
            </div>
          </form>
          <pre className="p-3.5 bg-slate-50 border border-slate-200 rounded-md font-mono text-xs text-slate-800 overflow-x-auto tabular-nums min-h-[92px]">
            {transferResponse ?? 'Submit a string to view the processed JSON response and timestamp.'}
          </pre>
        </section>
      </div>

      <section
        id="birthdays-panel"
        className={`border bg-white rounded-lg p-6 space-y-6 transition-colors ${
          focusSection === 'birthdays' ? 'border-slate-900' : 'border-slate-200'
        }`}
      >
        <div className="flex flex-wrap items-center justify-between gap-4 border-b border-slate-200 pb-4">
          <div className="space-y-1">
            <div className="flex items-center gap-3 font-mono text-sm">
              <span className="font-semibold text-emerald-700">GET</span>
              <span className="text-slate-300" aria-hidden="true">/</span>
              <span className="font-semibold text-sky-700">POST</span>
              <span className="text-slate-900 font-medium">/api/birthdays</span>
            </div>
            <p className="text-sm text-slate-600">
              List stored birthday items or add a new record with name, date, and an optional note.
            </p>
          </div>
          <button
            type="button"
            onClick={handleGetBirthdays}
            disabled={loadingKey === 'get-birthdays'}
            className="inline-flex items-center gap-1.5 px-3.5 py-2 text-xs font-medium text-slate-700 bg-white border border-slate-300 rounded-md hover:bg-slate-50 disabled:opacity-50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            <RefreshCw className="w-3.5 h-3.5" />
            <span>{loadingKey === 'get-birthdays' ? 'Refreshing...' : 'Fetch List'}</span>
          </button>
        </div>

        <form onSubmit={handleAddBirthday} className="grid grid-cols-1 md:grid-cols-12 gap-4 items-end">
          <div className="md:col-span-3 space-y-1.5">
            <label htmlFor="bday-name" className="block text-xs font-medium text-slate-700">
              name
            </label>
            <input
              id="bday-name"
              type="text"
              required
              value={nameInput}
              onChange={(e) => setNameInput(e.target.value)}
              placeholder="Aarav Patel"
              className="w-full px-3 py-2 text-sm text-slate-900 bg-white border border-slate-300 rounded-md focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900"
            />
          </div>
          <div className="md:col-span-3 space-y-1.5">
            <label htmlFor="bday-date" className="block text-xs font-medium text-slate-700">
              date
            </label>
            <input
              id="bday-date"
              type="date"
              required
              value={dateInput}
              onChange={(e) => setDateInput(e.target.value)}
              className="w-full px-3 py-2 text-sm font-mono tabular-nums text-slate-900 bg-white border border-slate-300 rounded-md focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900"
            />
          </div>
          <div className="md:col-span-4 space-y-1.5">
            <label htmlFor="bday-note" className="block text-xs font-medium text-slate-700">
              note (optional)
            </label>
            <input
              id="bday-note"
              type="text"
              value={noteInput}
              onChange={(e) => setNoteInput(e.target.value)}
              placeholder="College friend"
              className="w-full px-3 py-2 text-sm text-slate-900 bg-white border border-slate-300 rounded-md focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900"
            />
          </div>
          <div className="md:col-span-2">
            <button
              type="submit"
              disabled={loadingKey === 'add-birthday'}
              className="w-full inline-flex items-center justify-center gap-1.5 px-4 py-2 text-sm font-medium text-white bg-slate-900 rounded-md hover:bg-slate-800 disabled:opacity-50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900 focus-visible:ring-offset-2 transition-colors whitespace-nowrap cursor-pointer"
            >
              <Plus className="w-4 h-4" />
              <span>Add</span>
            </button>
          </div>
        </form>

        <div className="border-t border-slate-200 pt-5 space-y-4">
          {birthdays.length === 0 ? (
            <p className="text-sm text-slate-500 py-6 text-center bg-slate-50 border border-dashed border-slate-200 rounded-md">
              No birthday items stored yet. Add an entry above to populate <span className="font-mono text-slate-700">/api/birthdays</span>.
            </p>
          ) : (
            <div className="overflow-x-auto border border-slate-200 rounded-md">
              <table className="w-full text-left border-collapse text-sm">
                <thead>
                  <tr className="bg-slate-50 border-b border-slate-200 text-xs font-medium text-slate-600">
                    <th className="py-2.5 px-4 w-16">ID</th>
                    <th className="py-2.5 px-4">Name</th>
                    <th className="py-2.5 px-4">Date</th>
                    <th className="py-2.5 px-4">Note</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-200">
                  {birthdays.map((item) => (
                    <tr key={item.id} className="hover:bg-slate-50 transition-colors">
                      <td className="py-2.5 px-4 font-mono tabular-nums text-slate-500">{item.id}</td>
                      <td className="py-2.5 px-4 font-medium text-slate-900">{item.name}</td>
                      <td className="py-2.5 px-4 font-mono tabular-nums text-slate-700">{item.date}</td>
                      <td className="py-2.5 px-4 text-slate-600">{item.note ?? '—'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          {birthdaysResponse && (
            <pre className="p-3.5 bg-slate-50 border border-slate-200 rounded-md font-mono text-xs text-slate-800 overflow-x-auto tabular-nums">
              {birthdaysResponse}
            </pre>
          )}
        </div>
      </section>
    </div>
  );
}
