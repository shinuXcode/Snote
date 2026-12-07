"use client";

import { useState } from "react";
import type { CSSProperties } from "react";

const tools = [
  { id: "pen", label: "Pen", glyph: "✎", detail: "Write a thought" },
  { id: "highlighter", label: "Highlighter", glyph: "▰", detail: "Mark a key idea" },
  { id: "eraser", label: "Eraser", glyph: "⌫", detail: "Refine your page" },
  { id: "lasso", label: "Lasso", glyph: "◌", detail: "Select and move content" },
] as const;

const colors = [
  { name: "Ink", value: "#303a32" },
  { name: "Sage", value: "#718b68" },
  { name: "Blue", value: "#6689b8" },
  { name: "Terracotta", value: "#bd8068" },
];

export default function NotebookPlayground() {
  const [activeTool, setActiveTool] = useState<(typeof tools)[number]["id"]>("pen");
  const [activeColor, setActiveColor] = useState(colors[0].value);
  const [showHint, setShowHint] = useState(true);

  const selected = tools.find((tool) => tool.id === activeTool)!;

  return (
    <section className="playground-section" id="try-it">
      <div className="playground-copy">
        <span className="eyebrow"><i /> A SMALL INTERACTIVE PREVIEW</span>
        <h2 className="title">Explore the feel<br /><em>of a digital page.</em></h2>
        <p className="lead">Try the toolbar, switch ink colors, and explore a sample study page. This is a website demonstration—not a live connection to the Snotee app.</p>
        <div className="playground-note"><span className="playground-note-dot" /> {selected.detail}</div>
        <button className="playground-hint-toggle" type="button" onClick={() => setShowHint((value) => !value)} aria-expanded={showHint}>
          {showHint ? "Hide" : "Show"} demo notes
        </button>
        {showHint && <p className="playground-hint">The controls below demonstrate the product concept. For real handwriting, pressure response, and PDF annotation, install the app and test it on your device.</p>}
      </div>
      <div className="playground-device" aria-label="Interactive Snotee-style notebook preview">
        <div className="playground-topbar"><span className="playground-dots"><i /><i /><i /></span><span>Biology · Cell structure</span><span className="playground-save">LOCAL PREVIEW</span></div>
        <div className="playground-toolbar" role="toolbar" aria-label="Demo writing tools">
          {tools.map((tool) => <button key={tool.id} type="button" className={activeTool === tool.id ? "active" : ""} aria-pressed={activeTool === tool.id} aria-label={tool.label} title={tool.label} onClick={() => setActiveTool(tool.id)}>{tool.glyph}</button>)}
          <span className="playground-toolbar-divider" />
          {colors.map((color) => <button key={color.value} type="button" className={"playground-color " + (activeColor === color.value ? "active" : "")} style={{ "--swatch": color.value } as CSSProperties} aria-label={color.name + " ink"} aria-pressed={activeColor === color.value} onClick={() => setActiveColor(color.value)} />)}
        </div>
        <div className="playground-paper">
          <div className="playground-paper-meta">BIOLOGY / CHAPTER 04 <span>PAGE 01</span></div>
          <h3>Cell structure <em>& function</em></h3>
          <p className="playground-intro">A cell is the basic structural and functional unit of life.</p>
          <div className="playground-diagram" style={{ "--ink-color": activeColor } as React.CSSProperties}>
            <div className="playground-cell"><span /><i /><b /></div>
            <span className="playground-label label-nucleus">NUCLEUS</span>
            <span className="playground-label label-membrane">CELL MEMBRANE</span>
            <svg viewBox="0 0 380 90" aria-hidden="true"><path d="M8 56 C38 10 58 85 92 49 S147 18 174 54 222 82 250 46 302 18 329 50 356 64 372 30" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" /></svg>
          </div>
          <div className="playground-handwriting" style={{ color: activeColor }}>
            {activeTool === "eraser" ? <span className="erased-line">Mitochondria produce energy for the cell.</span> : activeTool === "lasso" ? <span className="selected-line">Cell membrane controls what enters and leaves.</span> : activeTool === "highlighter" ? <span className="highlight-line">Cell membrane controls what enters and leaves.</span> : <span>Cell membrane controls what enters and leaves.</span>}
          </div>
          <div className="playground-lines"><i /><i /><i /></div>
          <div className="playground-paper-footer">SNOTEE · STUDY NOTES</div>
        </div>
        <div className="playground-status"><span><i /> {selected.label} selected</span><span>Sample notebook · Not saved</span></div>
      </div>
    </section>
  );
}
