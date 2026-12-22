import { useState } from 'react';
import pubspecSource from '../../flutter_app/pubspec.yaml?raw';
import mainDartSource from '../../flutter_app/lib/main.dart?raw';
import birthdayModelSource from '../../flutter_app/lib/models/birthday.dart?raw';
import localDbSource from '../../flutter_app/lib/services/local_database.dart?raw';
import backupServiceSource from '../../flutter_app/lib/services/backup_service.dart?raw';
import cipherSource from '../../flutter_app/lib/services/secure_note_cipher.dart?raw';
import appConfigSource from '../../flutter_app/lib/config/app_config.dart?raw';
import syncServiceSource from '../../flutter_app/lib/services/sync_service.dart?raw';
import checklistSource from '../../flutter_app/lib/widgets/sync_verification_banner.dart?raw';
import homeScreenSource from '../../flutter_app/lib/screens/home_screen.dart?raw';
import addSheetSource from '../../flutter_app/lib/screens/add_birthday_sheet.dart?raw';
import backupSheetSource from '../../flutter_app/lib/screens/backup_sheet.dart?raw';
import testSource from '../../flutter_app/test/widget_test.dart?raw';
import backendTestSource from '../../tests/test_main.py?raw';
import workflowSource from '../../.github/workflows/build-apk.yml?raw';
import deploymentSource from '../../DEPLOYMENT.md?raw';
import releaseSource from '../../RELEASE.md?raw';
import releaseSummarySource from '../../RELEASE_SUMMARY.md?raw';
import keyPropsExampleSource from '../../flutter_app/android/key.properties.example?raw';
import envExampleSource from '../../.env.example?raw';
import { CodeViewer } from './CodeViewer';

interface FlutterFileTab {
  id: string;
  label: string;
  path: string;
  caption: string;
  content: string;
}

const FLUTTER_FILES: FlutterFileTab[] = [
  {
    id: 'home',
    label: 'home_screen.dart',
    path: 'flutter_app/lib/screens/home_screen.dart',
    caption: 'AppBar, upcoming highlights & CRUD',
    content: homeScreenSource,
  },
  {
    id: 'sheet',
    label: 'add_birthday_sheet.dart',
    path: 'flutter_app/lib/screens/add_birthday_sheet.dart',
    caption: 'Add/Edit birthday form',
    content: addSheetSource,
  },
  {
    id: 'backup-sheet',
    label: 'backup_sheet.dart',
    path: 'flutter_app/lib/screens/backup_sheet.dart',
    caption: 'Offline JSON export & import',
    content: backupSheetSource,
  },
  {
    id: 'backup',
    label: 'backup_service.dart',
    path: 'flutter_app/lib/services/backup_service.dart',
    caption: 'Backup JSON validation & dedup',
    content: backupServiceSource,
  },
  {
    id: 'db',
    label: 'local_database.dart',
    path: 'flutter_app/lib/services/local_database.dart',
    caption: 'SQLite insert, update, delete, sync',
    content: localDbSource,
  },
  {
    id: 'config',
    label: 'app_config.dart',
    path: 'flutter_app/lib/config/app_config.dart',
    caption: 'Render URL, X-Sync-Key & readiness',
    content: appConfigSource,
  },
  {
    id: 'sync',
    label: 'sync_service.dart',
    path: 'flutter_app/lib/services/sync_service.dart',
    caption: 'HTTPS-only sync & payload guards',
    content: syncServiceSource,
  },
  {
    id: 'cipher',
    label: 'secure_note_cipher.dart',
    path: 'flutter_app/lib/services/secure_note_cipher.dart',
    caption: 'Optional AES-256-GCM note cipher',
    content: cipherSource,
  },
  {
    id: 'checklist',
    label: 'sync_verification_banner.dart',
    path: 'flutter_app/lib/widgets/sync_verification_banner.dart',
    caption: 'Opt-in debug checklist',
    content: checklistSource,
  },
  {
    id: 'model',
    label: 'birthday.dart',
    path: 'flutter_app/lib/models/birthday.dart',
    caption: 'Birthday model',
    content: birthdayModelSource,
  },
  {
    id: 'main',
    label: 'main.dart',
    path: 'flutter_app/lib/main.dart',
    caption: 'Purple-pink theme & entry point',
    content: mainDartSource,
  },
  {
    id: 'pubspec',
    label: 'pubspec.yaml',
    path: 'flutter_app/pubspec.yaml',
    caption: 'Dependencies',
    content: pubspecSource,
  },
  {
    id: 'test',
    label: 'widget_test.dart',
    path: 'flutter_app/test/widget_test.dart',
    caption: 'Flutter unit & widget tests',
    content: testSource,
  },
  {
    id: 'py-test',
    label: 'test_main.py',
    path: 'tests/test_main.py',
    caption: 'FastAPI pytest suite',
    content: backendTestSource,
  },
  {
    id: 'workflow',
    label: 'build-apk.yml',
    path: '.github/workflows/build-apk.yml',
    caption: 'Debug APK & optional signed release',
    content: workflowSource,
  },
  {
    id: 'key-props',
    label: 'key.properties.example',
    path: 'flutter_app/android/key.properties.example',
    caption: 'Empty release signing template',
    content: keyPropsExampleSource,
  },
  {
    id: 'env-example',
    label: '.env.example',
    path: '.env.example',
    caption: 'ALLOWED_ORIGINS & SYNC_API_KEY template',
    content: envExampleSource,
  },
  {
    id: 'deploy',
    label: 'DEPLOYMENT.md',
    path: 'DEPLOYMENT.md',
    caption: 'Render, dart-define & smoke tests',
    content: deploymentSource,
  },
  {
    id: 'release',
    label: 'RELEASE.md',
    path: 'RELEASE.md',
    caption: 'Signing, monitoring & rollback guide',
    content: releaseSource,
  },
  {
    id: 'release-summary',
    label: 'RELEASE_SUMMARY.md',
    path: 'RELEASE_SUMMARY.md',
    caption: 'Final sign-off & maintenance playbook',
    content: releaseSummarySource,
  },
];

export function FlutterPreviewSection() {
  const [activeId, setActiveId] = useState<string>('home');
  const activeFile = FLUTTER_FILES.find((f) => f.id === activeId) ?? FLUTTER_FILES[0];

  return (
    <section id="flutter" className="space-y-6">
      <div className="space-y-1">
        <h2 className="text-xl font-bold text-slate-900">Flutter Backup, Sync &amp; Cold-Start Resilience</h2>
        <p className="text-sm text-slate-600">
          Purple-pink Material 3 theme, offline SQLite CRUD with optional AES-256-GCM note encryption, validated JSON
          export/import backups (<span className="font-mono">synced = false</span> on restore), HTTPS-only{' '}
          <span className="font-mono">AppConfig</span> with <span className="font-mono">X-Sync-Key</span> header
          support, and 502/503/timeout retry backoff.
        </p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
        <div className="lg:col-span-4 border border-slate-200 bg-white rounded-lg overflow-hidden">
          <div className="bg-gradient-to-r from-[#7C3AED] to-[#EC4899] px-4 py-3.5 text-white">
            <div className="text-base font-semibold">ऐप निर्माता साहिल कुर्रे</div>
          </div>
          <div className="p-4 bg-[#FDF8FF] space-y-3 min-h-[220px]">
            <div className="text-xs font-medium text-slate-600">Birthday Model &amp; Highlighting</div>
            <dl className="bg-white border border-slate-200 rounded-md divide-y divide-slate-200 text-xs font-mono">
              <div className="flex justify-between px-3 py-2">
                <dt className="text-slate-900">id</dt>
                <dd className="text-slate-500">INTEGER PK (nullable)</dd>
              </div>
              <div className="flex justify-between px-3 py-2">
                <dt className="text-slate-900">name</dt>
                <dd className="text-slate-500">TEXT NOT NULL</dd>
              </div>
              <div className="flex justify-between px-3 py-2">
                <dt className="text-slate-900">date</dt>
                <dd className="text-slate-500">TEXT NOT NULL</dd>
              </div>
              <div className="flex justify-between px-3 py-2">
                <dt className="text-slate-900">note</dt>
                <dd className="text-slate-500">TEXT (nullable)</dd>
              </div>
              <div className="flex justify-between px-3 py-2">
                <dt className="text-slate-900">synced</dt>
                <dd className="text-slate-500">BOOL (default false)</dd>
              </div>
            </dl>
            <div className="space-y-1.5 text-xs">
              <div className="px-3 py-2 rounded-md border border-[#EC4899] bg-[#FCE7F3] text-[#9D174D]">
                Today highlight · pink border &amp; countdown
              </div>
              <div className="px-3 py-2 rounded-md border border-[#A78BFA] bg-[#F3E8FF] text-[#5B21B6]">
                Next 7 days · purple highlight &amp; days left
              </div>
            </div>
          </div>
        </div>

        <div className="lg:col-span-8 space-y-3">
          <div
            role="tablist"
            aria-label="Flutter project files"
            className="flex flex-wrap items-center gap-1 p-1 bg-slate-100 rounded-lg border border-slate-200"
          >
            {FLUTTER_FILES.map((file) => {
              const isActive = file.id === activeFile.id;
              return (
                <button
                  key={file.id}
                  type="button"
                  role="tab"
                  aria-selected={isActive}
                  onClick={() => setActiveId(file.id)}
                  className={`px-2.5 py-1.5 text-xs font-mono rounded-md transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                    isActive
                      ? 'bg-white text-slate-900 shadow-sm font-medium'
                      : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  {file.label}
                </button>
              );
            })}
          </div>
          <CodeViewer
            filename={activeFile.path}
            caption={activeFile.caption}
            content={activeFile.content}
          />
        </div>
      </div>
    </section>
  );
}
