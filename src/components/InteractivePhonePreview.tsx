import { FormEvent, useEffect, useMemo, useState } from 'react';
import {
  AlarmClock,
  ArrowUpDown,
  Bell,
  Cake,
  Calendar as CalendarIcon,
  CalendarDays,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Cloud,
  CloudOff,
  Copy,
  Home,
  Lock,
  MapPin,
  Pencil,
  Plus,
  RefreshCw,
  Search,
  Settings,
  SlidersHorizontal,
  Trash2,
  X,
} from 'lucide-react';
import type { BirthdayItem } from './EndpointTester';

export interface PreviewBirthday extends BirthdayItem {
  synced: boolean;
}

type NavTab = 'home' | 'calendar' | 'reminders' | 'settings';
type BirthdayFilter = 'all' | 'today' | 'next7' | 'next30' | 'local' | 'synced';

interface InteractivePhonePreviewProps {
  baseUrl: string;
  onSyncExternalBirthdays?: (items: BirthdayItem[]) => void;
}

const STORAGE_KEY_ITEMS = 'birthday_reminder_preview_items_v1';
const STORAGE_KEY_TIME = 'birthday_reminder_preview_time_v1';
const STORAGE_KEY_WINDOW = 'birthday_reminder_preview_window_v1';

const INITIAL_USER_ITEM: PreviewBirthday[] = [
  {
    id: 1,
    name: 'sahil kurrey',
    date: '2003-06-13',
    note: 'sahil kurrey Happy Birthday dear',
    synced: false,
  },
];

const AVATAR_PALETTES = [
  { bg: 'bg-[#EDE9FE]', text: 'text-[#6D28D9]' },
  { bg: 'bg-[#FCE7F3]', text: 'text-[#BE185D]' },
  { bg: 'bg-[#CCFBF1]', text: 'text-[#0F766E]' },
  { bg: 'bg-[#DBEAFE]', text: 'text-[#1D4ED8]' },
  { bg: 'bg-[#FEF3C7]', text: 'text-[#B45309]' },
];

const MONTH_NAMES = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const WEEKDAYS = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

const FILTER_LABELS: Record<BirthdayFilter, string> = {
  all: 'All birthdays',
  today: 'Today',
  next7: 'Next 7 days',
  next30: 'Next 30 days',
  local: 'Local only',
  synced: 'Synced',
};

function dedupKey(name: string, date: string): string {
  return `${name.trim().toLowerCase()}|${date.trim()}`;
}

const SHORT_MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const MAX_DAYS_PER_MONTH = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

interface BirthdayDateParts {
  year: number | null;
  month: number;
  day: number;
}

function parseBirthdayParts(dateStr: string): BirthdayDateParts | null {
  const trimmed = dateStr.trim();
  const fullMatch = /^(\d{4})-(\d{2})-(\d{2})$/.exec(trimmed);
  if (fullMatch) {
    const year = Number(fullMatch[1]);
    const month = Number(fullMatch[2]);
    const day = Number(fullMatch[3]);
    if (month < 1 || month > 12 || day < 1) return null;
    const lastDay = new Date(year, month, 0).getDate();
    if (day > lastDay) return null;
    return { year, month, day };
  }

  const shortMatch = /^(\d{2})-(\d{2})$/.exec(trimmed);
  if (shortMatch) {
    const month = Number(shortMatch[1]);
    const day = Number(shortMatch[2]);
    if (month < 1 || month > 12 || day < 1 || day > MAX_DAYS_PER_MONTH[month - 1]) {
      return null;
    }
    return { year: null, month, day };
  }

  return null;
}

function safeBirthdayForYear(year: number, month: number, day: number): Date {
  const lastDay = new Date(year, month, 0).getDate();
  return new Date(year, month - 1, Math.min(day, lastDay));
}

function nextBirthdayDate(dateStr: string): Date | null {
  const parts = parseBirthdayParts(dateStr);
  if (!parts) return null;

  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  let next = safeBirthdayForYear(today.getFullYear(), parts.month, parts.day);
  if (next < today) {
    next = safeBirthdayForYear(today.getFullYear() + 1, parts.month, parts.day);
  }
  return next;
}

function daysUntilNextBirthday(dateStr: string): number | null {
  const next = nextBirthdayDate(dateStr);
  if (!next) return null;
  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  return Math.round((next.getTime() - today.getTime()) / 86400000);
}

function nextOccurrenceYear(dateStr: string): number | null {
  return nextBirthdayDate(dateStr)?.getFullYear() ?? null;
}

function getTurningAge(dateStr: string): number | null {
  const parts = parseBirthdayParts(dateStr);
  const nextYear = nextOccurrenceYear(dateStr);
  if (!parts || parts.year === null || nextYear === null) return null;
  const age = nextYear - parts.year;
  return age >= 0 ? age : null;
}

function formatBirthdayDisplay(dateStr: string): string {
  const parts = parseBirthdayParts(dateStr);
  if (!parts) return dateStr;
  const base = `${parts.day} ${SHORT_MONTHS[parts.month - 1]}`;
  return parts.year !== null ? `${base} ${parts.year}` : base;
}

function formatBirthdaySummary(dateStr: string, days: number | null): string {
  const base = formatBirthdayDisplay(dateStr);
  const countdown = formatCountdown(days);
  const nextYear = nextOccurrenceYear(dateStr);
  const age = getTurningAge(dateStr);
  const yearPart = nextYear !== null ? ` (${nextYear})` : '';
  const agePart = age !== null ? ` · Turns ${age}` : '';
  return `${base} · ${countdown}${yearPart}${agePart}`;
}

function formatCountdown(days: number | null): string {
  if (days === null) return 'Invalid date';
  if (days === 0) return 'Today';
  if (days === 1) return 'Tomorrow';
  return `In ${days} days`;
}

function getShortName(name: string): string {
  const trimmed = name.trim();
  if (!trimmed) return '?';
  return trimmed.split(/\s+/)[0];
}

function getInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return '?';
  if (parts.length === 1) return parts[0].slice(0, 1).toUpperCase();
  return `${parts[0].slice(0, 1)}${parts[1].slice(0, 1)}`.toUpperCase();
}

function getAvatarPalette(name: string) {
  let hash = 0;
  const normalized = name.trim().toLowerCase();
  for (let i = 0; i < normalized.length; i += 1) {
    hash = (hash * 31 + normalized.charCodeAt(i)) | 0;
  }
  return AVATAR_PALETTES[Math.abs(hash) % AVATAR_PALETTES.length];
}

function formatIsoDate(date: Date): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function formatDisplayTime(hhmm: string): string {
  const [hStr, mStr] = hhmm.split(':');
  const h = Number(hStr);
  const m = Number(mStr);
  if (!Number.isFinite(h) || !Number.isFinite(m)) return '09:00 AM';
  const suffix = h >= 12 ? 'PM' : 'AM';
  const h12 = h % 12 === 0 ? 12 : h % 12;
  return `${String(h12).padStart(2, '0')}:${String(m).padStart(2, '0')} ${suffix}`;
}

function occursOnDay(dateStr: string, year: number, monthIndex: number, day: number): boolean {
  const parts = parseBirthdayParts(dateStr);
  if (!parts) return false;
  const lastDay = new Date(year, monthIndex + 1, 0).getDate();
  const effectiveDay = Math.min(parts.day, lastDay);
  return parts.month === monthIndex + 1 && effectiveDay === day;
}

function isValidHttpsUrl(raw: string): boolean {
  const trimmed = raw.trim();
  if (!trimmed) return false;
  try {
    const parsed = new URL(trimmed);
    return parsed.protocol === 'https:' && parsed.hostname.length > 0;
  } catch {
    return false;
  }
}

export function InteractivePhonePreview({
  baseUrl,
  onSyncExternalBirthdays,
}: InteractivePhonePreviewProps) {
  const [items, setItems] = useState<PreviewBirthday[]>(() => {
    try {
      const saved = window.localStorage.getItem(STORAGE_KEY_ITEMS);
      if (saved) {
        const parsed = JSON.parse(saved);
        if (Array.isArray(parsed)) return parsed as PreviewBirthday[];
      }
    } catch {
      // Ignore storage read errors in restricted frames.
    }
    return INITIAL_USER_ITEM;
  });

  const [reminderTime, setReminderTime] = useState<string>(() => {
    try {
      return window.localStorage.getItem(STORAGE_KEY_TIME) || '09:00';
    } catch {
      return '09:00';
    }
  });

  const [upcomingWindow, setUpcomingWindow] = useState<number>(() => {
    try {
      const saved = Number(window.localStorage.getItem(STORAGE_KEY_WINDOW));
      if (saved === 7 || saved === 14 || saved === 30) return saved;
    } catch {
      // Ignore storage read errors.
    }
    return 7;
  });

  const [activeTab, setActiveTab] = useState<NavTab>('home');
  const [searchQuery, setSearchQuery] = useState('');
  const [activeFilter, setActiveFilter] = useState<BirthdayFilter>('all');
  const [showFilterMenu, setShowFilterMenu] = useState(false);

  const [syncStatus, setSyncStatus] = useState<'offline' | 'waking' | 'synced'>('offline');
  const [isSyncing, setIsSyncing] = useState(false);
  const [toast, setToast] = useState<string | null>(null);

  const now = new Date();
  const [calYear, setCalYear] = useState(now.getFullYear());
  const [calMonth, setCalMonth] = useState(now.getMonth());
  const [selectedIsoDate, setSelectedIsoDate] = useState(() => formatIsoDate(now));

  // Add / Edit modal state
  const [formOpen, setFormOpen] = useState(false);
  const [editingItem, setEditingItem] = useState<PreviewBirthday | null>(null);
  const [formName, setFormName] = useState('');
  const [formMonth, setFormMonth] = useState<number>(now.getMonth() + 1);
  const [formDay, setFormDay] = useState<number>(now.getDate());
  const [formYear, setFormYear] = useState('');
  const [formNote, setFormNote] = useState('');
  const [formError, setFormError] = useState<string | null>(null);

  // Delete confirmation modal state
  const [deleteTarget, setDeleteTarget] = useState<PreviewBirthday | null>(null);

  // Backup modal state
  const [backupOpen, setBackupOpen] = useState(false);
  const [importText, setImportText] = useState('');
  const [backupMsg, setBackupMsg] = useState<{ text: string; isError: boolean } | null>(null);

  useEffect(() => {
    try {
      window.localStorage.setItem(STORAGE_KEY_ITEMS, JSON.stringify(items));
    } catch {
      // Ignore storage errors.
    }
  }, [items]);

  useEffect(() => {
    try {
      window.localStorage.setItem(STORAGE_KEY_TIME, reminderTime);
    } catch {
      // Ignore storage errors.
    }
  }, [reminderTime]);

  useEffect(() => {
    try {
      window.localStorage.setItem(STORAGE_KEY_WINDOW, String(upcomingWindow));
    } catch {
      // Ignore storage errors.
    }
  }, [upcomingWindow]);

  useEffect(() => {
    if (!toast) return;
    const timer = window.setTimeout(() => setToast(null), 2600);
    return () => window.clearTimeout(timer);
  }, [toast]);

  const trimmedBase = baseUrl.trim().replace(/\/+$/, '');
  const hasInvalidBase = trimmedBase.length > 0 && !isValidHttpsUrl(trimmedBase);
  const isHttpsReady = isValidHttpsUrl(trimmedBase);
  const readinessLabel = hasInvalidBase
    ? 'Invalid URL (HTTPS)'
    : isHttpsReady
      ? 'HTTPS ready'
      : 'Offline mode';

  const statusLabel =
    syncStatus === 'synced'
      ? 'Synced'
      : syncStatus === 'waking'
        ? 'Server Waking Up'
        : 'Offline/Saved Locally';

  const sortedItems = useMemo(() => {
    return [...items].sort((a, b) => {
      const da = daysUntilNextBirthday(a.date) ?? 99999;
      const db = daysUntilNextBirthday(b.date) ?? 99999;
      if (da !== db) return da - db;
      return a.name.toLowerCase().localeCompare(b.name.toLowerCase());
    });
  }, [items]);

  const upcomingCount = useMemo(() => {
    return sortedItems.filter((item) => {
      const days = daysUntilNextBirthday(item.date);
      return days !== null && days >= 0 && days <= upcomingWindow;
    }).length;
  }, [sortedItems, upcomingWindow]);

  const unsyncedCount = useMemo(() => items.filter((i) => !i.synced).length, [items]);

  const filteredItems = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return sortedItems.filter((item) => {
      if (q) {
        const hit =
          item.name.toLowerCase().includes(q) ||
          item.date.toLowerCase().includes(q) ||
          (item.note ?? '').toLowerCase().includes(q);
        if (!hit) return false;
      }
      const days = daysUntilNextBirthday(item.date);
      switch (activeFilter) {
        case 'today':
          return days === 0;
        case 'next7':
          return days !== null && days >= 0 && days <= 7;
        case 'next30':
          return days !== null && days >= 0 && days <= 30;
        case 'local':
          return !item.synced;
        case 'synced':
          return item.synced;
        default:
          return true;
      }
    });
  }, [sortedItems, searchQuery, activeFilter]);

  const exportedJson = useMemo(() => {
    return JSON.stringify(
      {
        version: 1,
        encrypted_notes: false,
        exported_at: new Date().toISOString(),
        birthdays: items.map((item) => ({
          name: item.name,
          date: item.date,
          note: item.note,
        })),
      },
      null,
      2,
    );
  }, [items]);

  const openAddForm = (initialDate?: string) => {
    const today = new Date();
    const parsed = initialDate ? parseBirthdayParts(initialDate) : null;
    setEditingItem(null);
    setFormName('');
    setFormMonth(parsed?.month ?? today.getMonth() + 1);
    setFormDay(parsed?.day ?? today.getDate());
    setFormYear(parsed?.year ? String(parsed.year) : '');
    setFormNote('');
    setFormError(null);
    setFormOpen(true);
  };

  const openEditForm = (item: PreviewBirthday) => {
    const today = new Date();
    const parsed = parseBirthdayParts(item.date);
    setEditingItem(item);
    setFormName(item.name);
    setFormMonth(parsed?.month ?? today.getMonth() + 1);
    setFormDay(parsed?.day ?? today.getDate());
    setFormYear(parsed?.year ? String(parsed.year) : '');
    setFormNote(item.note ?? '');
    setFormError(null);
    setFormOpen(true);
  };

  const composeFormDate = (month: number, day: number, rawYear: string): string => {
    const m = String(month).padStart(2, '0');
    const d = String(day).padStart(2, '0');
    const trimmedYear = rawYear.trim();
    if (!trimmedYear) return `${m}-${d}`;
    return `${trimmedYear}-${m}-${d}`;
  };

  const handleSaveForm = (event: FormEvent) => {
    event.preventDefault();
    const cleanName = formName.trim();
    const cleanYear = formYear.trim();
    const cleanNote = formNote.trim() || null;
    const currentYear = new Date().getFullYear();

    if (!cleanName) {
      setFormError('Name is required.');
      return;
    }

    if (cleanYear) {
      if (!/^\d{4}$/.test(cleanYear)) {
        setFormError('Birth year must be 4 digits (e.g. 2003), or leave it empty.');
        return;
      }
      const yearNum = Number(cleanYear);
      if (yearNum < 1900 || yearNum > currentYear) {
        setFormError(`Enter a birth year between 1900 and ${currentYear}, or leave it empty.`);
        return;
      }
      const lastDay = new Date(yearNum, formMonth, 0).getDate();
      if (formDay > lastDay) {
        setFormError('Feb 29 only exists in leap years. Clear birth year or pick Feb 28.');
        return;
      }
    }

    const cleanDate = composeFormDate(formMonth, formDay, cleanYear);

    if (editingItem) {
      setItems((prev) =>
        prev.map((row) =>
          row.id === editingItem.id
            ? { ...row, name: cleanName, date: cleanDate, note: cleanNote, synced: false }
            : row,
        ),
      );
      setToast(`Updated ${cleanName} locally.`);
    } else {
      const nextId = items.reduce((max, row) => Math.max(max, row.id), 0) + 1;
      setItems((prev) => [
        ...prev,
        { id: nextId, name: cleanName, date: cleanDate, note: cleanNote, synced: false },
      ]);
      setToast(`Saved ${cleanName} locally.`);
    }

    setSyncStatus('offline');
    setFormOpen(false);
  };

  const handleConfirmDelete = () => {
    if (!deleteTarget) return;
    setItems((prev) => prev.filter((row) => row.id !== deleteTarget.id));
    setToast(`Deleted ${deleteTarget.name}.`);
    setDeleteTarget(null);
  };

  const handleCopyWish = async (item: PreviewBirthday) => {
    const note = item.note?.trim();
    const wish = note
      ? `Happy Birthday ${item.name}! 🎉 ${note}`
      : `Happy Birthday ${item.name}! Wishing you joy, health, and success 🎉`;
    try {
      await navigator.clipboard.writeText(wish);
      setToast(`Wish copied for ${item.name}.`);
    } catch {
      setToast('Copy not permitted in this browser frame.');
    }
  };

  const handleCopyBackup = async () => {
    try {
      await navigator.clipboard.writeText(exportedJson);
      setBackupMsg({ text: 'Backup JSON copied to clipboard.', isError: false });
    } catch {
      setBackupMsg({ text: 'Select the JSON box above and copy manually.', isError: true });
    }
  };

  const handleRestoreBackup = () => {
    const raw = importText.trim();
    if (!raw) {
      setBackupMsg({ text: 'Paste a JSON backup before restoring.', isError: true });
      return;
    }
    if (new TextEncoder().encode(raw).length > 500000) {
      setBackupMsg({ text: 'Backup exceeds 500,000 bytes.', isError: true });
      return;
    }

    let decoded: unknown;
    try {
      decoded = JSON.parse(raw);
    } catch {
      setBackupMsg({ text: 'Invalid JSON format. Check your backup text.', isError: true });
      return;
    }

    const rawList = Array.isArray(decoded)
      ? decoded
      : decoded && typeof decoded === 'object' && Array.isArray((decoded as { birthdays?: unknown }).birthdays)
        ? (decoded as { birthdays: unknown[] }).birthdays
        : null;

    if (!rawList) {
      setBackupMsg({ text: 'Expected a JSON array or {"birthdays": [...]}.', isError: true });
      return;
    }

    const seen = new Set(items.map((i) => dedupKey(i.name, i.date)));
    let nextId = items.reduce((max, row) => Math.max(max, row.id), 0) + 1;
    let imported = 0;
    let duplicates = 0;
    let invalid = 0;
    const additions: PreviewBirthday[] = [];

    for (const entry of rawList) {
      if (!entry || typeof entry !== 'object') {
        invalid += 1;
        continue;
      }
      const record = entry as Record<string, unknown>;
      if (typeof record.name !== 'string' || typeof record.date !== 'string') {
        invalid += 1;
        continue;
      }
      if (record.note != null && typeof record.note !== 'string') {
        invalid += 1;
        continue;
      }
      const name = record.name.trim();
      const date = record.date.trim();
      const note = typeof record.note === 'string' && record.note.trim() ? record.note.trim() : null;
      if (!name || name.length > 120 || !date || date.length > 64 || (note && note.length > 500)) {
        invalid += 1;
        continue;
      }
      const key = dedupKey(name, date);
      if (seen.has(key)) {
        duplicates += 1;
        continue;
      }
      seen.add(key);
      additions.push({ id: nextId, name, date, note, synced: false });
      nextId += 1;
      imported += 1;
    }

    if (additions.length > 0) {
      setItems((prev) => [...prev, ...additions]);
      setSyncStatus('offline');
    }
    setBackupMsg({
      text: `Restored ${imported} (synced = false), skipped ${duplicates} duplicate(s), ${invalid} invalid.`,
      isError: false,
    });
  };

  const handleSync = async () => {
    if (isSyncing) return;
    if (!isHttpsReady) {
      setSyncStatus('offline');
      setToast(
        hasInvalidBase
          ? 'Offline/Saved Locally — API_BASE_URL must use https://.'
          : 'Offline/Saved Locally — enter a Render HTTPS URL above to sync.',
      );
      return;
    }

    setIsSyncing(true);
    setSyncStatus('waking');
    try {
      const unsynced = items.filter((item) => !item.synced);
      const uploadedIds = new Set<number>();

      for (const item of unsynced) {
        const res = await fetch(`${trimmedBase}/api/birthdays`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            name: item.name,
            date: item.date,
            note: item.note,
          }),
        });
        if (res.status === 401) {
          setSyncStatus('offline');
          setToast('HTTP 401 — SYNC_API_KEY enabled on Render. Sync via Flutter APK.');
          return;
        }
        if (res.ok) uploadedIds.add(item.id);
      }

      const listRes = await fetch(`${trimmedBase}/api/birthdays`);
      if (listRes.status === 401) {
        setSyncStatus('offline');
        setToast('HTTP 401 — SYNC_API_KEY enabled on Render. Sync via Flutter APK.');
        return;
      }
      if (!listRes.ok) {
        setSyncStatus('offline');
        setToast(`Server returned HTTP ${listRes.status}. Saved locally.`);
        return;
      }

      const remote = (await listRes.json()) as BirthdayItem[];
      onSyncExternalBirthdays?.(remote);

      setItems((prev) => {
        const updated = prev.map((row) =>
          uploadedIds.has(row.id) ? { ...row, synced: true } : row,
        );
        const seen = new Set(updated.map((r) => dedupKey(r.name, r.date)));
        let nextId = updated.reduce((max, r) => Math.max(max, r.id), 0) + 1;
        for (const r of remote) {
          const key = dedupKey(r.name, r.date);
          if (seen.has(key)) continue;
          seen.add(key);
          updated.push({ id: nextId, name: r.name, date: r.date, note: r.note ?? null, synced: true });
          nextId += 1;
        }
        return updated;
      });
      setSyncStatus('synced');
      setToast(`Synced ${uploadedIds.size} sent (${remote.length} on server).`);
    } catch {
      setSyncStatus('offline');
      setToast('Offline/Saved Locally — unable to reach Render server.');
    } finally {
      setIsSyncing(false);
    }
  };

  // Calendar grid helpers
  const firstDayOfMonth = new Date(calYear, calMonth, 1).getDay();
  const daysInMonth = new Date(calYear, calMonth + 1, 0).getDate();
  const todayIso = formatIsoDate(now);
  const selectedDayParts = selectedIsoDate.split('-').map(Number);
  const selectedDayItems = items.filter((b) =>
    occursOnDay(b.date, selectedDayParts[0], selectedDayParts[1] - 1, selectedDayParts[2]),
  );
  const monthItems = items
    .filter((b) => {
      const parts = parseBirthdayParts(b.date);
      return parts !== null && parts.month === calMonth + 1;
    })
    .sort((a, b) => (parseBirthdayParts(a.date)?.day ?? 99) - (parseBirthdayParts(b.date)?.day ?? 99));

  const changeMonth = (delta: number) => {
    const next = new Date(calYear, calMonth + delta, 1);
    setCalYear(next.getFullYear());
    setCalMonth(next.getMonth());
  };

  const todayList = sortedItems.filter((i) => daysUntilNextBirthday(i.date) === 0);
  const soonList = sortedItems.filter((i) => {
    const d = daysUntilNextBirthday(i.date);
    return d !== null && d > 0 && d <= upcomingWindow;
  });
  const laterList = sortedItems.filter((i) => {
    const d = daysUntilNextBirthday(i.date);
    return d !== null && d > upcomingWindow;
  });

  const stripBg =
    syncStatus === 'synced'
      ? 'bg-[#DCFCE7]'
      : syncStatus === 'waking'
        ? 'bg-[#FEF3C7]'
        : 'bg-[#F3E8FF]';
  const stripText =
    syncStatus === 'synced'
      ? 'text-[#166534]'
      : syncStatus === 'waking'
        ? 'text-[#92400E]'
        : 'text-[#5B21B6]';

  return (
    <div className="relative mx-auto w-full max-w-[360px] rounded-[28px] border-[6px] border-slate-900 bg-[#FDF8FF] shadow-xl overflow-hidden flex flex-col h-[690px]">
      {/* AppBar + blended status strip */}
      <div className={stripBg}>
        <div className="bg-gradient-to-r from-[#7C3AED] to-[#EC4899] px-4 py-3.5 text-white rounded-b-[20px] flex items-center justify-between gap-2 shadow-sm">
          <span className="text-[15px] font-semibold truncate">ऐप निर्माता साहिल कुर्रे</span>
          <div className="flex items-center gap-1 shrink-0">
            <button
              type="button"
              onClick={() => {
                setBackupMsg(null);
                setBackupOpen(true);
              }}
              title="Backup & Restore JSON"
              aria-label="Backup and Restore JSON"
              className="p-1.5 rounded-full hover:bg-white/20 transition-colors cursor-pointer"
            >
              <ArrowUpDown className="w-4 h-4" />
            </button>
            <button
              type="button"
              onClick={handleSync}
              disabled={isSyncing}
              title="Sync with backend"
              aria-label="Sync with backend"
              className="p-1.5 rounded-full hover:bg-white/20 disabled:opacity-60 transition-colors cursor-pointer"
            >
              <RefreshCw className={`w-4 h-4 ${isSyncing ? 'animate-spin' : ''}`} />
            </button>
          </div>
        </div>
        <div className="px-4 py-2 flex items-center justify-between text-[11px]">
          <span className={`font-semibold ${stripText}`}>{statusLabel}</span>
          <span className="inline-flex items-center gap-1.5 text-slate-600 font-medium">
            <span
              className={`w-2 h-2 rounded-full ${
                hasInvalidBase ? 'bg-red-500' : 'bg-emerald-500'
              }`}
            />
            {readinessLabel}
          </span>
        </div>
      </div>

      {/* Scrollable active tab body */}
      <div className="flex-1 overflow-y-auto px-3.5 py-3 space-y-3 pb-20">
        {activeTab === 'home' && (
          <>
            {/* Search bar + Filter */}
            <div className="relative">
              <div className="flex items-center bg-white border border-slate-300 rounded-[14px] px-3 py-2 shadow-sm gap-2">
                <Search className="w-4 h-4 text-slate-500 shrink-0" />
                <input
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder="Search birthdays..."
                  aria-label="Search birthdays"
                  className="w-full text-xs text-slate-900 placeholder:text-slate-500 bg-transparent focus:outline-none"
                />
                {searchQuery && (
                  <button
                    type="button"
                    onClick={() => setSearchQuery('')}
                    aria-label="Clear search"
                    className="text-slate-400 hover:text-slate-700 cursor-pointer"
                  >
                    <X className="w-3.5 h-3.5" />
                  </button>
                )}
                <button
                  type="button"
                  onClick={() => setShowFilterMenu((v) => !v)}
                  aria-label="Filter birthdays"
                  className={`p-1 rounded-md transition-colors cursor-pointer ${
                    activeFilter !== 'all'
                      ? 'text-[#7C3AED] bg-[#F3E8FF]'
                      : 'text-slate-500 hover:bg-slate-100'
                  }`}
                >
                  <SlidersHorizontal className="w-4 h-4" />
                </button>
              </div>
              {showFilterMenu && (
                <div className="absolute right-0 mt-1.5 w-44 bg-white border border-slate-200 rounded-xl shadow-lg py-1 z-20">
                  {(Object.keys(FILTER_LABELS) as BirthdayFilter[]).map((key) => (
                    <button
                      key={key}
                      type="button"
                      onClick={() => {
                        setActiveFilter(key);
                        setShowFilterMenu(false);
                      }}
                      className={`w-full text-left px-3 py-1.5 text-xs flex items-center justify-between hover:bg-[#F3E8FF] cursor-pointer ${
                        activeFilter === key ? 'font-semibold text-[#5B21B6]' : 'text-slate-700'
                      }`}
                    >
                      <span>{FILTER_LABELS[key]}</span>
                      {activeFilter === key && <CheckCircle2 className="w-3.5 h-3.5" />}
                    </button>
                  ))}
                </div>
              )}
              {activeFilter !== 'all' && (
                <button
                  type="button"
                  onClick={() => setActiveFilter('all')}
                  className="mt-2 inline-flex items-center gap-1 px-2.5 py-1 rounded-lg text-[11px] font-semibold bg-[#F3E8FF] text-[#5B21B6] border border-[#C4B5FD] cursor-pointer"
                >
                  {FILTER_LABELS[activeFilter]}
                  <X className="w-3 h-3" />
                </button>
              )}
            </div>

            {/* Upcoming Birthdays horizontal strip */}
            {sortedItems.length > 0 && !searchQuery.trim() && activeFilter === 'all' && (
              <div className="space-y-2">
                <h3 className="text-[13px] font-bold text-slate-900">Upcoming Birthdays</h3>
                <div className="flex gap-2.5 overflow-x-auto pb-1">
                  {sortedItems.map((item) => {
                    const days = daysUntilNextBirthday(item.date);
                    const isToday = days === 0;
                    const isSoon = days !== null && days <= upcomingWindow;
                    const palette = getAvatarPalette(item.name);
                    return (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => openEditForm(item)}
                        className={`shrink-0 w-[136px] rounded-[14px] border p-2 flex items-center gap-2 text-left shadow-sm transition-colors cursor-pointer ${
                          isToday
                            ? 'bg-[#FFF1F7] border-[#EC4899]'
                            : isSoon
                              ? 'bg-white border-[#C4B5FD]'
                              : 'bg-white border-slate-200'
                        }`}
                      >
                        <div
                          className={`w-9 h-9 rounded-full ${palette.bg} ${palette.text} text-xs font-bold flex items-center justify-center shrink-0`}
                        >
                          {getInitials(item.name)}
                        </div>
                        <div className="min-w-0">
                          <div className="text-xs font-semibold text-[#1E1B4B] truncate">
                            {getShortName(item.name)}
                          </div>
                          <div
                            className={`text-[11px] truncate ${
                              isToday
                                ? 'font-bold text-[#DB2777]'
                                : isSoon
                                  ? 'font-medium text-[#6D28D9]'
                                  : 'text-slate-500'
                            }`}
                          >
                            {isToday ? 'Today 🎉' : formatCountdown(days)}
                          </div>
                        </div>
                      </button>
                    );
                  })}
                </div>
              </div>
            )}

            {/* Main birthday cards */}
            {filteredItems.length === 0 ? (
              <div className="bg-white border border-slate-200 rounded-2xl p-6 text-center space-y-2">
                <p className="text-xs font-medium text-slate-600">
                  {items.length === 0
                    ? 'No birthdays saved yet. Tap "+ Add Birthday".'
                    : 'No matching birthdays found.'}
                </p>
                {items.length > 0 && (
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery('');
                      setActiveFilter('all');
                    }}
                    className="text-xs font-semibold text-[#7C3AED] hover:underline cursor-pointer"
                  >
                    Clear search &amp; filter
                  </button>
                )}
              </div>
            ) : (
              <div className="space-y-2.5">
                {filteredItems.map((item) => {
                  const days = daysUntilNextBirthday(item.date);
                  const isToday = days === 0;
                  const isSoon = days !== null && days >= 0 && days <= upcomingWindow;
                  return (
                    <div
                      key={item.id}
                      onClick={() => openEditForm(item)}
                      className={`rounded-[16px] border p-3.5 shadow-sm flex items-center gap-2 transition-colors cursor-pointer ${
                        isToday
                          ? 'bg-[#FCE7F3] border-[#EC4899]'
                          : isSoon
                            ? 'bg-[#F9F5FF] border-[#C4B5FD]'
                            : 'bg-white border-slate-200'
                      }`}
                    >
                      <div className="flex-1 min-w-0 space-y-1.5">
                        <div className="text-sm font-bold text-[#1E1B4B] truncate">
                          {isToday ? `${item.name} — Today` : item.name}
                        </div>
                        <div
                          className={`flex items-center gap-1.5 text-[11px] font-medium ${
                            isToday
                              ? 'text-[#9D174D]'
                              : isSoon
                                ? 'text-[#5B21B6]'
                                : 'text-slate-600'
                          }`}
                        >
                          <CalendarIcon className="w-3 h-3 shrink-0" />
                          <span>{formatBirthdaySummary(item.date, days)}</span>
                        </div>
                        <div
                          className={`flex items-center gap-1.5 text-[11px] ${
                            item.synced ? 'text-emerald-700 font-medium' : 'text-slate-500'
                          }`}
                        >
                          {item.synced ? (
                            <Cloud className="w-3 h-3 shrink-0" />
                          ) : (
                            <MapPin className="w-3 h-3 shrink-0" />
                          )}
                          <span>{item.synced ? 'Synced' : 'Local only'}</span>
                        </div>
                        {item.note && (
                          <div
                            className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-[10px] text-[11px] text-slate-700 max-w-full ${
                              isToday ? 'bg-[#FDF2F8]' : 'bg-[#F3EFFF]'
                            }`}
                          >
                            <Cake className="w-3 h-3 text-[#7C3AED] shrink-0" />
                            <span className="truncate">{item.note}</span>
                          </div>
                        )}
                      </div>
                      <div className="flex items-center gap-0.5 shrink-0">
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            openEditForm(item);
                          }}
                          aria-label={`Edit ${item.name}`}
                          className="p-1.5 rounded-full text-slate-500 hover:bg-slate-100 hover:text-slate-800 cursor-pointer"
                        >
                          <Pencil className="w-4 h-4" />
                        </button>
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            setDeleteTarget(item);
                          }}
                          aria-label={`Delete ${item.name}`}
                          className="p-1.5 rounded-full text-slate-500 hover:bg-red-50 hover:text-red-600 cursor-pointer"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </>
        )}

        {activeTab === 'calendar' && (
          <div className="space-y-3">
            <div className="bg-white border border-slate-200 rounded-[16px] p-3 shadow-sm space-y-2.5">
              <div className="flex items-center justify-between gap-1">
                <button
                  type="button"
                  onClick={() => changeMonth(-1)}
                  aria-label="Previous month"
                  className="p-1 rounded-full hover:bg-slate-100 cursor-pointer"
                >
                  <ChevronLeft className="w-4 h-4" />
                </button>
                <span className="text-sm font-bold text-[#1E1B4B] truncate">
                  {MONTH_NAMES[calMonth]} {calYear}
                </span>
                <div className="flex items-center gap-0.5">
                  <button
                    type="button"
                    onClick={() => {
                      const t = new Date();
                      setCalYear(t.getFullYear());
                      setCalMonth(t.getMonth());
                      setSelectedIsoDate(formatIsoDate(t));
                    }}
                    className="px-2 py-0.5 text-[11px] font-semibold text-[#7C3AED] hover:bg-[#F3E8FF] rounded-md cursor-pointer"
                  >
                    Today
                  </button>
                  <button
                    type="button"
                    onClick={() => changeMonth(1)}
                    aria-label="Next month"
                    className="p-1 rounded-full hover:bg-slate-100 cursor-pointer"
                  >
                    <ChevronRight className="w-4 h-4" />
                  </button>
                </div>
              </div>

              <div className="grid grid-cols-7 text-center text-[10px] font-semibold text-slate-500">
                {WEEKDAYS.map((d, idx) => (
                  <div key={`${d}-${idx}`}>{d}</div>
                ))}
              </div>

              <div className="grid grid-cols-7 gap-1">
                {Array.from({ length: firstDayOfMonth }).map((_, idx) => (
                  <div key={`blank-${idx}`} />
                ))}
                {Array.from({ length: daysInMonth }).map((_, idx) => {
                  const day = idx + 1;
                  const iso = `${calYear}-${String(calMonth + 1).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
                  const isSelected = iso === selectedIsoDate;
                  const isToday = iso === todayIso;
                  const hasBday = items.some((b) => occursOnDay(b.date, calYear, calMonth, day));
                  return (
                    <button
                      key={iso}
                      type="button"
                      onClick={() => setSelectedIsoDate(iso)}
                      className={`h-8 rounded-lg flex flex-col items-center justify-center text-[11px] transition-colors cursor-pointer ${
                        isSelected
                          ? 'bg-[#7C3AED] text-white font-bold'
                          : isToday
                            ? 'bg-[#F3E8FF] text-[#5B21B6] font-bold border border-[#A78BFA]'
                            : 'text-slate-700 hover:bg-slate-100'
                      }`}
                    >
                      <span>{day}</span>
                      {hasBday && (
                        <span
                          className={`w-1 h-1 rounded-full ${
                            isSelected ? 'bg-white' : 'bg-[#EC4899]'
                          }`}
                        />
                      )}
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="flex items-center justify-between">
              <span className="text-xs font-bold text-slate-900">
                On {selectedDayParts[2]} {SHORT_MONTHS[selectedDayParts[1] - 1]} ({selectedDayParts[0]})
              </span>
              <button
                type="button"
                onClick={() => openAddForm(selectedIsoDate.slice(5))}
                className="text-[11px] font-semibold text-[#7C3AED] hover:underline cursor-pointer"
              >
                + Add on date
              </button>
            </div>

            {selectedDayItems.length === 0 ? (
              <div className="bg-white border border-slate-200 rounded-xl p-3 text-xs text-slate-500">
                No birthdays on this date.
              </div>
            ) : (
              selectedDayItems.map((item) => (
                <div
                  key={item.id}
                  onClick={() => openEditForm(item)}
                  className="bg-white border border-slate-200 rounded-xl p-3 flex items-center justify-between cursor-pointer"
                >
                  <div>
                    <div className="text-xs font-bold text-[#1E1B4B]">{item.name}</div>
                    <div className="text-[11px] text-slate-500">{formatBirthdayDisplay(item.date)}</div>
                  </div>
                  <Pencil className="w-3.5 h-3.5 text-slate-400" />
                </div>
              ))
            )}

            {monthItems.length > 0 && (
              <div className="space-y-1.5 pt-1">
                <div className="text-xs font-bold text-slate-600">
                  All in {MONTH_NAMES[calMonth]} ({monthItems.length})
                </div>
                {monthItems.map((item) => (
                  <div
                    key={item.id}
                    onClick={() => openEditForm(item)}
                    className="bg-white border border-slate-200 rounded-xl px-3 py-2 flex items-center justify-between cursor-pointer"
                  >
                    <span className="text-xs font-semibold text-[#1E1B4B]">{item.name}</span>
                    <span className="text-[11px] font-mono text-slate-500">
                      {formatBirthdayDisplay(item.date)}
                    </span>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {activeTab === 'reminders' && (
          <div className="space-y-3">
            <div className="rounded-[16px] border border-[#D8B4FE] bg-gradient-to-r from-[#F3E8FF] to-[#FCE7F3] p-3 flex items-center gap-2.5">
              <div className="w-9 h-9 rounded-full bg-white flex items-center justify-center shrink-0">
                <AlarmClock className="w-4 h-4 text-[#7C3AED]" />
              </div>
              <div className="flex-1 min-w-0">
                <div className="text-xs font-bold text-[#3B0764] truncate">
                  Reminder time: {formatDisplayTime(reminderTime)}
                </div>
                <div className="text-[10px] text-[#5B21B6]">
                  Window: Next {upcomingWindow} days · saved locally
                </div>
              </div>
              <input
                type="time"
                value={reminderTime}
                aria-label="Reminder time"
                onChange={(e) => {
                  const val = e.target.value;
                  if (!val) return;
                  setReminderTime(val);
                  setToast(`Reminder time set to ${formatDisplayTime(val)}.`);
                }}
                className="text-[10px] font-mono bg-white border border-[#C4B5FD] rounded-md px-1.5 py-1 text-[#3B0764]"
              />
            </div>

            {todayList.length > 0 && (
              <ReminderGroup
                title={`Today (${todayList.length})`}
                tone="today"
                items={todayList}
                onCopyWish={handleCopyWish}
                onEdit={openEditForm}
              />
            )}
            {soonList.length > 0 && (
              <ReminderGroup
                title={`Next ${upcomingWindow} Days (${soonList.length})`}
                tone="soon"
                items={soonList}
                onCopyWish={handleCopyWish}
                onEdit={openEditForm}
              />
            )}
            {laterList.length > 0 && (
              <ReminderGroup
                title={`Coming Later (${laterList.length})`}
                tone="later"
                items={laterList}
                onCopyWish={handleCopyWish}
                onEdit={openEditForm}
              />
            )}
            {sortedItems.length === 0 && (
              <div className="bg-white border border-slate-200 rounded-xl p-5 text-center text-xs text-slate-500">
                Add a birthday to see upcoming reminders.
              </div>
            )}
          </div>
        )}

        {activeTab === 'settings' && (
          <div className="space-y-3">
            <div className="bg-white border border-slate-200 rounded-[16px] p-3 flex items-center gap-3 shadow-sm">
              <div className="w-10 h-10 rounded-full bg-gradient-to-r from-[#7C3AED] to-[#EC4899] text-white flex items-center justify-center shrink-0">
                <Cake className="w-5 h-5" />
              </div>
              <div className="min-w-0">
                <div className="text-sm font-bold text-[#1E1B4B] truncate">ऐप निर्माता साहिल कुर्रे</div>
                <div className="text-[11px] text-slate-500">
                  {items.length} saved · {upcomingCount} upcoming · {unsyncedCount} local only
                </div>
              </div>
            </div>

            <div className="bg-white border border-slate-200 rounded-[16px] p-3 space-y-2.5 shadow-sm">
              <div className="text-[11px] font-bold text-[#5B21B6]">Sync &amp; Backup</div>
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2 min-w-0">
                  {isHttpsReady ? (
                    <Cloud className="w-4 h-4 text-[#7C3AED] shrink-0" />
                  ) : (
                    <CloudOff className="w-4 h-4 text-[#7C3AED] shrink-0" />
                  )}
                  <div className="min-w-0">
                    <div className="text-xs font-semibold text-slate-900">Backend Status</div>
                    <div className="text-[10px] text-slate-500 truncate">{readinessLabel}</div>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={handleSync}
                  disabled={isSyncing}
                  className="px-2.5 py-1 text-[11px] font-semibold border border-[#C4B5FD] text-[#5B21B6] rounded-lg hover:bg-[#F3E8FF] cursor-pointer"
                >
                  {isSyncing ? 'Syncing...' : 'Sync Now'}
                </button>
              </div>
              <button
                type="button"
                onClick={() => {
                  setBackupMsg(null);
                  setBackupOpen(true);
                }}
                className="w-full pt-2 border-t border-slate-100 flex items-center justify-between text-left cursor-pointer"
              >
                <div className="flex items-center gap-2">
                  <ArrowUpDown className="w-4 h-4 text-[#7C3AED]" />
                  <div>
                    <div className="text-xs font-semibold text-slate-900">Offline Backup &amp; Restore</div>
                    <div className="text-[10px] text-slate-500">Export or restore JSON backup</div>
                  </div>
                </div>
                <ChevronRight className="w-4 h-4 text-slate-400" />
              </button>
            </div>

            <div className="bg-white border border-slate-200 rounded-[16px] p-3 space-y-2.5 shadow-sm">
              <div className="text-[11px] font-bold text-[#5B21B6]">Reminder Preferences</div>
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2">
                  <AlarmClock className="w-4 h-4 text-[#7C3AED]" />
                  <div>
                    <div className="text-xs font-semibold text-slate-900">Reminder Time</div>
                    <div className="text-[10px] text-slate-500">{formatDisplayTime(reminderTime)} · local</div>
                  </div>
                </div>
                <input
                  type="time"
                  value={reminderTime}
                  aria-label="Preferred reminder time"
                  onChange={(e) => {
                    const val = e.target.value;
                    if (!val) return;
                    setReminderTime(val);
                    setToast(`Reminder time set to ${formatDisplayTime(val)}.`);
                  }}
                  className="text-[10px] font-mono bg-slate-50 border border-slate-300 rounded-md px-1.5 py-1"
                />
              </div>
              <div className="pt-2 border-t border-slate-100 space-y-1.5">
                <div className="text-xs font-semibold text-slate-900">Upcoming Highlight Window</div>
                <div className="flex gap-1.5">
                  {[7, 14, 30].map((d) => (
                    <button
                      key={d}
                      type="button"
                      onClick={() => setUpcomingWindow(d)}
                      className={`px-2.5 py-1 rounded-lg text-[11px] font-semibold border cursor-pointer ${
                        upcomingWindow === d
                          ? 'bg-[#EDE9FE] border-[#A78BFA] text-[#5B21B6]'
                          : 'bg-white border-slate-200 text-slate-600'
                      }`}
                    >
                      {d} days
                    </button>
                  ))}
                </div>
              </div>
              <div className="pt-2 border-t border-slate-100 flex items-center gap-2">
                <Lock className="w-4 h-4 text-[#7C3AED] shrink-0" />
                <div>
                  <div className="text-xs font-semibold text-slate-900">Local Note Encryption</div>
                  <div className="text-[10px] text-slate-500">
                    AES-256-GCM supported in Android APK via LOCAL_ENCRYPTION_KEY
                  </div>
                </div>
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Floating + Add Birthday button */}
      {(activeTab === 'home' || activeTab === 'calendar') && (
        <button
          type="button"
          onClick={() => openAddForm(activeTab === 'calendar' ? selectedIsoDate : undefined)}
          className="absolute right-3.5 bottom-[74px] inline-flex items-center gap-1.5 px-4 py-2.5 rounded-[18px] bg-[#EC4899] hover:bg-[#DB2777] text-white text-xs font-semibold shadow-lg transition-colors cursor-pointer"
        >
          <Plus className="w-4 h-4" />
          <span>Add Birthday</span>
        </button>
      )}

      {/* Toast snackbar */}
      {toast && (
        <div className="absolute left-3 right-3 bottom-[72px] bg-slate-900 text-white text-[11px] px-3 py-2 rounded-lg shadow-lg z-30">
          {toast}
        </div>
      )}

      {/* 4-tab working Bottom Navigation Bar */}
      <nav
        aria-label="App preview navigation"
        className="bg-white border-t border-slate-200 grid grid-cols-4 h-[60px] shrink-0"
      >
        {(
          [
            { id: 'home', label: 'Home', Icon: Home },
            { id: 'calendar', label: 'Calendar', Icon: CalendarDays },
            { id: 'reminders', label: 'Reminders', Icon: Bell },
            { id: 'settings', label: 'Settings', Icon: Settings },
          ] as const
        ).map(({ id, label, Icon }) => {
          const active = activeTab === id;
          return (
            <button
              key={id}
              type="button"
              onClick={() => setActiveTab(id)}
              className="flex flex-col items-center justify-between pb-1.5 hover:bg-slate-50 transition-colors cursor-pointer relative"
            >
              <span
                className={`h-[3px] w-10 rounded-b-sm ${
                  active ? 'bg-[#7C3AED]' : 'bg-transparent'
                }`}
              />
              <span className="relative">
                <Icon className={`w-[18px] h-[18px] ${active ? 'text-[#7C3AED]' : 'text-slate-500'}`} />
                {id === 'reminders' && upcomingCount > 0 && (
                  <span className="absolute -top-0.5 -right-0.5 w-2 h-2 rounded-full bg-[#7C3AED]" />
                )}
              </span>
              <span
                className={`text-[10px] ${
                  active ? 'text-[#7C3AED] font-bold' : 'text-slate-500 font-medium'
                }`}
              >
                {label}
              </span>
            </button>
          );
        })}
      </nav>

      {/* Add / Edit Birthday Modal */}
      {formOpen && (
        <div className="absolute inset-0 bg-slate-900/45 z-40 flex items-end">
          <form
            onSubmit={handleSaveForm}
            className="w-full bg-white rounded-t-3xl p-4 space-y-3 shadow-2xl"
          >
            <div className="flex items-center justify-between">
              <h4 className="text-base font-bold text-[#1E1B4B]">
                {editingItem ? 'Edit Birthday' : 'Add Birthday'}
              </h4>
              <button
                type="button"
                onClick={() => setFormOpen(false)}
                className="p-1 rounded-full hover:bg-slate-100 cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            {formError && <p className="text-xs text-red-700 bg-red-50 px-2.5 py-1.5 rounded-lg">{formError}</p>}
            <input
              type="text"
              maxLength={120}
              value={formName}
              onChange={(e) => setFormName(e.target.value)}
              placeholder="Name"
              className="w-full px-3 py-2 text-xs border border-slate-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-[#7C3AED]"
            />
            <div className="grid grid-cols-5 gap-2">
              <div className="col-span-3 space-y-1">
                <label className="text-[10px] font-semibold text-slate-600">Month</label>
                <select
                  aria-label="Birthday Month"
                  value={formMonth}
                  onChange={(e) => {
                    const nextMonth = Number(e.target.value);
                    setFormMonth(nextMonth);
                    const maxDay = MAX_DAYS_PER_MONTH[nextMonth - 1];
                    if (formDay > maxDay) setFormDay(maxDay);
                  }}
                  className="w-full px-2.5 py-2 text-xs border border-slate-300 rounded-lg bg-white focus:outline-none focus:ring-2 focus:ring-[#7C3AED]"
                >
                  {MONTH_NAMES.map((mName, idx) => (
                    <option key={mName} value={idx + 1}>
                      {mName}
                    </option>
                  ))}
                </select>
              </div>
              <div className="col-span-2 space-y-1">
                <label className="text-[10px] font-semibold text-slate-600">Day</label>
                <select
                  aria-label="Birthday Day"
                  value={formDay}
                  onChange={(e) => setFormDay(Number(e.target.value))}
                  className="w-full px-2.5 py-2 text-xs border border-slate-300 rounded-lg bg-white focus:outline-none focus:ring-2 focus:ring-[#7C3AED]"
                >
                  {Array.from({ length: MAX_DAYS_PER_MONTH[formMonth - 1] }, (_, i) => i + 1).map(
                    (d) => (
                      <option key={d} value={d}>
                        {d}
                      </option>
                    ),
                  )}
                </select>
              </div>
            </div>
            <div className="space-y-1">
              <div className="flex items-center justify-between">
                <label className="text-[10px] font-semibold text-slate-600">
                  Birth Year (optional)
                </label>
                {formYear && (
                  <button
                    type="button"
                    onClick={() => setFormYear('')}
                    className="text-[10px] font-semibold text-[#7C3AED] hover:underline cursor-pointer"
                  >
                    Clear year
                  </button>
                )}
              </div>
              <input
                type="text"
                inputMode="numeric"
                maxLength={4}
                value={formYear}
                onChange={(e) => setFormYear(e.target.value.replace(/\D/g, '').slice(0, 4))}
                placeholder="Leave empty or e.g. 2003"
                className="w-full px-3 py-2 text-xs font-mono border border-slate-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-[#7C3AED]"
              />
              <p className="text-[10px] text-[#5B21B6]">
                {(() => {
                  const trimmedYr = formYear.trim();
                  if (trimmedYr && !/^\d{4}$/.test(trimmedYr)) {
                    return 'Enter 4-digit birth year (e.g. 2003) or leave empty.';
                  }
                  const candidate = composeFormDate(formMonth, formDay, trimmedYr);
                  const parsed = parseBirthdayParts(candidate);
                  if (!parsed) {
                    return 'Feb 29 only exists in leap years — clear year or choose Feb 28.';
                  }
                  const nextYr = nextOccurrenceYear(candidate);
                  const age = getTurningAge(candidate);
                  if (age !== null && nextYr !== null) {
                    return `Next: ${formDay} ${SHORT_MONTHS[formMonth - 1]} ${nextYr} · Turns ${age}`;
                  }
                  if (nextYr !== null) {
                    return `Next: ${formDay} ${SHORT_MONTHS[formMonth - 1]} ${nextYr} (auto-updates every year)`;
                  }
                  return 'Year is optional — app auto-tracks current & next year.';
                })()}
              </p>
            </div>
            <textarea
              rows={2}
              maxLength={500}
              value={formNote}
              onChange={(e) => setFormNote(e.target.value)}
              placeholder="Note (optional)"
              className="w-full px-3 py-2 text-xs border border-slate-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-[#7C3AED]"
            />
            <div className="grid grid-cols-2 gap-2.5 pt-1">
              <button
                type="button"
                onClick={() => setFormOpen(false)}
                className="py-2 text-xs font-semibold border border-slate-300 text-slate-700 rounded-full hover:bg-slate-50 cursor-pointer"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="py-2 text-xs font-semibold bg-[#7C3AED] hover:bg-[#6D28D9] text-white rounded-full cursor-pointer"
              >
                {editingItem ? 'Update Locally' : 'Save Locally'}
              </button>
            </div>
          </form>
        </div>
      )}

      {/* Delete Confirmation Modal */}
      {deleteTarget && (
        <div className="absolute inset-0 bg-slate-900/45 z-40 flex items-center justify-center p-5">
          <div className="w-full bg-white rounded-2xl p-4 space-y-3 shadow-2xl">
            <h4 className="text-sm font-bold text-slate-900">Delete Birthday</h4>
            <p className="text-xs text-slate-600">
              Remove <span className="font-semibold">{deleteTarget.name}</span> from local preview?
            </p>
            <div className="flex justify-end gap-2">
              <button
                type="button"
                onClick={() => setDeleteTarget(null)}
                className="px-3 py-1.5 text-xs font-semibold text-slate-600 hover:bg-slate-100 rounded-lg cursor-pointer"
              >
                Cancel
              </button>
              <button
                type="button"
                onClick={handleConfirmDelete}
                className="px-3 py-1.5 text-xs font-semibold bg-[#7C3AED] text-white rounded-lg hover:bg-[#6D28D9] cursor-pointer"
              >
                Delete
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Offline Backup & Restore Modal */}
      {backupOpen && (
        <div className="absolute inset-0 bg-slate-900/45 z-40 flex items-end">
          <div className="w-full max-h-[88%] overflow-y-auto bg-white rounded-t-3xl p-4 space-y-2.5 shadow-2xl">
            <div className="flex items-center justify-between">
              <h4 className="text-sm font-bold text-[#1E1B4B]">Offline Backup &amp; Restore</h4>
              <button
                type="button"
                onClick={() => setBackupOpen(false)}
                className="p-1 rounded-full hover:bg-slate-100 cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <div className="text-[11px] font-semibold text-slate-600">
              Export ({items.length} local item(s))
            </div>
            <pre className="max-h-28 overflow-auto bg-slate-50 border border-slate-200 rounded-lg p-2 text-[10px] font-mono text-slate-700">
              {exportedJson}
            </pre>
            <button
              type="button"
              onClick={handleCopyBackup}
              className="w-full py-1.5 text-xs font-semibold border border-[#C4B5FD] text-[#5B21B6] rounded-full hover:bg-[#F3E8FF] inline-flex items-center justify-center gap-1.5 cursor-pointer"
            >
              <Copy className="w-3.5 h-3.5" />
              <span>Copy Backup JSON</span>
            </button>
            <div className="text-[11px] font-semibold text-slate-600 pt-1">Import JSON Backup</div>
            <textarea
              rows={3}
              value={importText}
              onChange={(e) => setImportText(e.target.value)}
              placeholder='{"birthdays":[{"name":"Aarav","date":"1998-05-14"}]}'
              className="w-full p-2 text-[10px] font-mono border border-slate-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-[#7C3AED]"
            />
            {backupMsg && (
              <p className={`text-[11px] ${backupMsg.isError ? 'text-red-700' : 'text-emerald-700'}`}>
                {backupMsg.text}
              </p>
            )}
            <div className="grid grid-cols-2 gap-2 pt-1">
              <button
                type="button"
                onClick={() => setBackupOpen(false)}
                className="py-2 text-xs font-semibold border border-slate-300 rounded-full cursor-pointer"
              >
                Close
              </button>
              <button
                type="button"
                onClick={handleRestoreBackup}
                className="py-2 text-xs font-semibold bg-[#7C3AED] text-white rounded-full cursor-pointer"
              >
                Restore Backup
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

function ReminderGroup({
  title,
  tone,
  items,
  onCopyWish,
  onEdit,
}: {
  title: string;
  tone: 'today' | 'soon' | 'later';
  items: PreviewBirthday[];
  onCopyWish: (item: PreviewBirthday) => void;
  onEdit: (item: PreviewBirthday) => void;
}) {
  const heading =
    tone === 'today' ? 'text-[#9D174D]' : tone === 'soon' ? 'text-[#5B21B6]' : 'text-slate-600';
  const card =
    tone === 'today'
      ? 'bg-[#FCE7F3] border-[#EC4899]'
      : tone === 'soon'
        ? 'bg-[#F5F0FF] border-[#C4B5FD]'
        : 'bg-white border-slate-200';
  return (
    <div className="space-y-1.5">
      <div className={`text-xs font-bold ${heading}`}>{title}</div>
      {items.map((item) => {
        const days = daysUntilNextBirthday(item.date);
        return (
          <div key={item.id} className={`border rounded-[14px] px-3 py-2 flex items-center gap-2 ${card}`}>
            <div className="flex-1 min-w-0">
              <div className="text-xs font-bold text-[#1E1B4B] truncate">{item.name}</div>
              <div className="text-[11px] text-slate-600">
                {formatBirthdaySummary(item.date, days)}
              </div>
            </div>
            <button
              type="button"
              onClick={() => onCopyWish(item)}
              aria-label={`Copy wish for ${item.name}`}
              className="p-1.5 rounded-full text-[#7C3AED] hover:bg-white/70 cursor-pointer"
            >
              <Copy className="w-3.5 h-3.5" />
            </button>
            <button
              type="button"
              onClick={() => onEdit(item)}
              aria-label={`Edit ${item.name}`}
              className="p-1.5 rounded-full text-slate-500 hover:bg-white/70 cursor-pointer"
            >
              <Pencil className="w-3.5 h-3.5" />
            </button>
          </div>
        );
      })}
    </div>
  );
}
