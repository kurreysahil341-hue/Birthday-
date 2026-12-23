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
import upcomingStripSource from '../../flutter_app/lib/widgets/upcoming_strip.dart?raw';
import calendarTabSource from '../../flutter_app/lib/widgets/calendar_tab.dart?raw';
import remindersTabSource from '../../flutter_app/lib/widgets/reminders_tab.dart?raw';
import settingsTabSource from '../../flutter_app/lib/widgets/settings_tab.dart?raw';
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
import { InteractivePhonePreview } from './InteractivePhonePreview';
import type { BirthdayItem } from './EndpointTester';

interface FlutterPreviewSectionProps {
  baseUrl?: string;
  onRemoteBirthdaysLoaded?: (items: BirthdayItem[]) => void;
}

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
    id: 'upcoming',
    label: 'upcoming_strip.dart',
    path: 'flutter_app/lib/widgets/upcoming_strip.dart',
    caption: 'Horizontal upcoming birthday strip',
    content: upcomingStripSource,
  },
  {
    id: 'calendar-tab',
    label: 'calendar_tab.dart',
    path: 'flutter_app/lib/widgets/calendar_tab.dart',
    caption: 'Monthly calendar & day list',
    content: calendarTabSource,
  },
  {
    id: 'reminders-tab',
    label: 'reminders_tab.dart',
    path: 'flutter_app/lib/widgets/reminders_tab.dart',
    caption: 'Grouped reminders & wish copy',
    content: remindersTabSource,
  },
  {
    id: 'settings-tab',
    label: 'settings_tab.dart',
    path: 'flutter_app/lib/widgets/settings_tab.dart',
    caption: 'Sync, backup, time & preferences',
    content: settingsTabSource,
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

export function FlutterPreviewSection({
  baseUrl = '',
  onRemoteBirthdaysLoaded,
}: FlutterPreviewSectionProps) {
  const [activeId, setActiveId] = useState<string>('home');
  const activeFile = FLUTTER_FILES.find((f) => f.id === activeId) ?? FLUTTER_FILES[0];

  return (
    <section id="flutter" className="space-y-6">
      <div className="space-y-1">
        <h2 className="text-xl font-bold text-slate-900">Live App Preview &amp; Flutter Source</h2>
        <p className="text-sm text-slate-600">
          Interactive preview matching the Android app: working search &amp; filter, horizontal Upcoming Birthdays,
          4-tab bottom navigation (<span className="font-mono">Home</span>, <span className="font-mono">Calendar</span>,{' '}
          <span className="font-mono">Reminders</span>, <span className="font-mono">Settings</span>), Add/Edit/Delete,
          reminder time picker, offline JSON backup/restore, and HTTPS sync.
        </p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
        <div className="lg:col-span-5">
          <InteractivePhonePreview
            baseUrl={baseUrl}
            onSyncExternalBirthdays={onRemoteBirthdaysLoaded}
          />
        </div>

        <div className="lg:col-span-7 space-y-3">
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
