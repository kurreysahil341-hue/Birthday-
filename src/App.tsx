import { useRef, useState } from 'react';
import { Check, Copy } from 'lucide-react';
import mainPySource from '../main.py?raw';
import requirementsSource from '../requirements.txt?raw';
import { CodeViewer } from './components/CodeViewer';
import { BirthdayItem, EndpointTester } from './components/EndpointTester';
import { FlutterPreviewSection } from './components/FlutterPreviewSection';

const RENDER_START_CMD = 'uvicorn main:app --host 0.0.0.0 --port $PORT';

export default function App() {
  const [baseUrl, setBaseUrl] = useState('');
  const [birthdays, setBirthdays] = useState<BirthdayItem[]>([]);
  const [nextId, setNextId] = useState(1);
  const [copiedCmd, setCopiedCmd] = useState(false);
  const [focusSection, setFocusSection] = useState<string | null>(null);
  const endpointsRef = useRef<HTMLDivElement>(null);

  const handleLocalAddBirthday = (name: string, date: string, note: string | null): BirthdayItem => {
    const item: BirthdayItem = { id: nextId, name, date, note };
    setNextId((prev) => prev + 1);
    setBirthdays((prev) => [...prev, item]);
    return item;
  };

  const handleJumpToAdd = () => {
    setFocusSection('birthdays');
    endpointsRef.current?.scrollIntoView({ behavior: 'smooth', block: 'center' });
    const input = document.getElementById('bday-name');
    if (input instanceof HTMLInputElement) {
      window.setTimeout(() => input.focus(), 250);
    }
    window.setTimeout(() => setFocusSection(null), 1600);
  };

  const handleCopyCommand = async () => {
    try {
      await navigator.clipboard.writeText(RENDER_START_CMD);
      setCopiedCmd(true);
      window.setTimeout(() => setCopiedCmd(false), 1800);
    } catch {
      setCopiedCmd(false);
    }
  };

  const modeLabel = baseUrl.trim() ? 'Connected to custom URL' : 'Browser preview mode (matches main.py)';

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <header className="border-b border-slate-200 bg-white sticky top-0 z-10">
        <div className="max-w-6xl mx-auto px-6 h-16 flex items-center justify-between gap-8">
          <a
            href="#overview"
            className="font-display text-lg font-bold tracking-tight text-slate-900 whitespace-nowrap shrink-0"
          >
            Birthday Reminder App
          </a>

          <nav className="hidden md:flex items-center gap-6 text-sm font-medium text-slate-600">
            <a href="#overview" className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0">
              Overview
            </a>
            <a href="#flutter" className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0">
              App Preview
            </a>
            <a href="#endpoints" className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0">
              Endpoints
            </a>
            <a href="#files" className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0">
              Source Files
            </a>
            <a href="#render" className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0">
              Render Setup
            </a>
          </nav>

          <button
            type="button"
            onClick={handleJumpToAdd}
            className="px-4 py-2 text-xs font-medium text-white bg-slate-900 rounded-md hover:bg-slate-800 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900 focus-visible:ring-offset-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            Add Birthday
          </button>
        </div>
      </header>

      <main className="max-w-6xl mx-auto px-6 py-10 space-y-12">
        <section id="overview" className="space-y-6">
          <div className="max-w-3xl space-y-3">
            <h1 className="text-3xl md:text-4xl font-bold tracking-tight text-slate-900">
              FastAPI backend for Render and Flutter
            </h1>
            <p className="text-base text-slate-600 leading-relaxed">
              Includes <span className="font-mono text-sm text-slate-800">main.py</span> and{' '}
              <span className="font-mono text-sm text-slate-800">requirements.txt</span> with CORS enabled for Flutter
              clients, <span className="font-mono text-sm text-slate-800">PORT</span> environment configuration, and the
              transfer and birthday reminder routes.
            </p>
            <div className="flex flex-wrap items-center gap-2 text-xs text-slate-500 pt-1">
              <span>Creator: Sahil Kurre</span>
              <span aria-hidden="true">·</span>
              <span>Default Port: 8000</span>
              <span aria-hidden="true">·</span>
              <span>FastAPI + Uvicorn + Pydantic</span>
            </div>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 border border-slate-200 bg-white rounded-lg divide-y md:divide-y-0 md:divide-x divide-slate-200">
            <div className="p-5 space-y-1">
              <div className="text-xs font-medium text-slate-500">Endpoints</div>
              <div className="text-xl font-semibold text-slate-900 font-mono tabular-nums">4 routes</div>
              <div className="text-xs text-slate-600 font-mono">/, /api/transfer, /api/birthdays</div>
            </div>
            <div className="p-5 space-y-1">
              <div className="text-xs font-medium text-slate-500">Stored in Preview</div>
              <div className="text-xl font-semibold text-slate-900 font-mono tabular-nums">
                {birthdays.length} {birthdays.length === 1 ? 'entry' : 'entries'}
              </div>
              <div className="text-xs text-slate-600">{modeLabel}</div>
            </div>
            <div className="p-5 space-y-1.5">
              <label htmlFor="render-base-url" className="block text-xs font-medium text-slate-500">
                Optional live backend URL
              </label>
              <input
                id="render-base-url"
                type="url"
                value={baseUrl}
                onChange={(e) => setBaseUrl(e.target.value)}
                placeholder="https://your-app.onrender.com"
                className="w-full px-3 py-1.5 text-xs font-mono text-slate-900 bg-slate-50 border border-slate-200 rounded-md focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900"
              />
            </div>
          </div>
        </section>

        <FlutterPreviewSection
          baseUrl={baseUrl}
          onRemoteBirthdaysLoaded={setBirthdays}
        />

        <section id="endpoints" ref={endpointsRef} className="space-y-4">
          <div className="space-y-1">
            <h2 className="text-xl font-bold text-slate-900">Endpoint Tester</h2>
            <p className="text-sm text-slate-600">
              Test every route using the exact JSON contracts defined in <span className="font-mono">main.py</span>.
              Leave the backend URL blank to run locally in browser memory, or paste your Render URL to call the deployed server.
            </p>
          </div>
          <EndpointTester
            baseUrl={baseUrl}
            birthdays={birthdays}
            onLocalAddBirthday={handleLocalAddBirthday}
            onRemoteBirthdaysLoaded={setBirthdays}
            focusSection={focusSection}
          />
        </section>

        <section id="files" className="space-y-4">
          <div className="space-y-1">
            <h2 className="text-xl font-bold text-slate-900">Backend Source Files</h2>
            <p className="text-sm text-slate-600">
              Rendered directly from the generated repository files so the preview stays exact.
            </p>
          </div>
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
            <div className="lg:col-span-8">
              <CodeViewer
                filename="main.py"
                caption="FastAPI entry point"
                content={mainPySource}
              />
            </div>
            <div className="lg:col-span-4 space-y-6">
              <CodeViewer
                filename="requirements.txt"
                caption="Python dependencies"
                content={requirementsSource}
              />
              <div id="render" className="border border-slate-200 bg-white rounded-lg p-5 space-y-4">
                <h3 className="text-sm font-semibold text-slate-900">Render Deployment</h3>
                <dl className="space-y-3 text-sm">
                  <div>
                    <dt className="text-xs text-slate-500">Build Command</dt>
                    <dd className="font-mono text-xs text-slate-800 mt-0.5">pip install -r requirements.txt</dd>
                  </div>
                  <div>
                    <dt className="text-xs text-slate-500">Start Command</dt>
                    <dd className="mt-1 flex items-center justify-between gap-2 bg-slate-50 border border-slate-200 rounded-md px-3 py-2">
                      <code className="font-mono text-xs text-slate-900 break-all">{RENDER_START_CMD}</code>
                      <button
                        type="button"
                        onClick={handleCopyCommand}
                        aria-label="Copy Render start command"
                        className="text-slate-600 hover:text-slate-900 shrink-0 cursor-pointer"
                      >
                        {copiedCmd ? <Check className="w-3.5 h-3.5 text-emerald-700" /> : <Copy className="w-3.5 h-3.5" />}
                      </button>
                    </dd>
                  </div>
                  <div>
                    <dt className="text-xs text-slate-500">Environment Variables</dt>
                    <dd className="text-xs text-slate-600 mt-0.5 space-y-1">
                      <div>
                        <span className="font-mono text-slate-800">ALLOWED_ORIGINS</span> — comma-separated origins (no <span className="font-mono">*</span>)
                      </div>
                      <div>
                        <span className="font-mono text-slate-800">SYNC_API_KEY</span> — optional shared <span className="font-mono">X-Sync-Key</span>
                      </div>
                      <div>
                        <span className="font-mono text-slate-800">PORT</span> — managed by Render (defaults to <span className="font-mono tabular-nums">8000</span>)
                      </div>
                    </dd>
                  </div>
                  <div>
                    <dt className="text-xs text-slate-500">Full Checklist</dt>
                    <dd className="text-xs text-slate-600 mt-0.5">
                      See <span className="font-mono text-slate-800">DEPLOYMENT.md</span> below for{' '}
                      <span className="font-mono text-slate-800">--dart-define</span> APK commands and post-deploy smoke tests.
                    </dd>
                  </div>
                </dl>
              </div>
            </div>
          </div>
        </section>
      </main>

      <footer className="border-t border-slate-200 bg-white mt-12">
        <div className="max-w-6xl mx-auto px-6 py-5 flex flex-wrap items-center justify-between gap-4 text-xs text-slate-500">
          <span>Birthday Reminder App · Sahil Kurre</span>
          <span>Ready for Render deployment and Flutter clients</span>
        </div>
      </footer>
    </div>
  );
}
