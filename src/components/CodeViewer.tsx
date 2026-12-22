import { useState } from 'react';
import { Check, Copy } from 'lucide-react';

interface CodeViewerProps {
  filename: string;
  content: string;
  caption?: string;
}

export function CodeViewer({ filename, content, caption }: CodeViewerProps) {
  const [copied, setCopied] = useState(false);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(content);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 1800);
    } catch {
      setCopied(false);
    }
  };

  return (
    <div className="border border-slate-200 bg-white rounded-lg overflow-hidden">
      <div className="flex items-center justify-between gap-4 px-4 py-3 border-b border-slate-200 bg-slate-50">
        <div className="flex items-center gap-3 min-w-0">
          <span className="font-mono text-sm font-medium text-slate-900 truncate">
            {filename}
          </span>
          {caption && (
            <>
              <span className="text-slate-300" aria-hidden="true">·</span>
              <span className="text-xs text-slate-500 truncate">{caption}</span>
            </>
          )}
        </div>
        <button
          type="button"
          onClick={handleCopy}
          className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-slate-700 bg-white border border-slate-200 rounded-md hover:bg-slate-100 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-slate-900 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          aria-label={`Copy ${filename}`}
        >
          {copied ? <Check className="w-3.5 h-3.5 text-emerald-700" /> : <Copy className="w-3.5 h-3.5" />}
          <span>{copied ? 'Copied' : 'Copy'}</span>
        </button>
      </div>
      <pre className="p-4 overflow-x-auto text-[13px] leading-relaxed font-mono text-slate-800 bg-white">
        <code>{content}</code>
      </pre>
    </div>
  );
}
