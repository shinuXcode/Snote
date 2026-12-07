import Link from "next/link";
import type { ReactNode } from "react";
import Icon from "./Icon";
import NotebookPlayground from "./NotebookPlayground";

const features = [
  ["pen", "Natural handwriting", "Capture ideas with a dedicated writing surface, stylus-oriented input, and a selection of writing tools. Device hardware and app version affect the experience."],
  ["flow", "PDF reading & annotation", "Bring study material and reference documents into your workflow. Read, mark up, and keep related notes together."],
  ["organize", "Notebooks that stay yours", "Create and organize notes locally. Keep your work available without depending on a Snotee-hosted account or always-on connection."],
  ["open", "Open source, by design", "Snotee is developed in public. Inspect the code, follow releases, report issues, and help shape the product."],
  ["cube", "Flexible pages & tools", "Use page layouts, rich text, shapes, images, and other editor tools where supported by your installed release."],
  ["lock", "Portable by choice", "Use the documented encrypted .snote backup workflow to move work between devices. Keep independent copies and verify restores."]
] as const;

const workflows = [
  { number: "01", eyebrow: "FOR STUDY", title: "Turn a lesson into notes you can revisit.", body: "Write explanations, sketch diagrams, collect key ideas, and build revision material in a notebook that is ready when you are.", tags: ["Handwriting", "Study notes", "Diagrams"] },
  { number: "02", eyebrow: "FOR READING", title: "Keep your documents and thinking close.", body: "Use the PDF workflow to read course material and make annotations alongside your study process. Check the current release for exact platform support.", tags: ["PDF workflow", "Reading", "Annotation"] },
  { number: "03", eyebrow: "FOR EVERYDAY IDEAS", title: "Give unfinished thoughts somewhere to go.", body: "Start with a blank page, type a thought, draw a connection, or collect references. Your workspace should help you think—not interrupt you.", tags: ["Freeform notes", "Rich text", "Local-first"] }
];

function WorkspacePreview() {
  return <div className="hero-product-stage" aria-label="Illustrative Snotee notebook interface preview">
    <div className="hero-product-glow" />
    <div className="hero-product-window">
      <div className="hero-product-chrome"><span className="hero-product-dots"><i /><i /><i /></span><span>Biology / Cell structure</span><span className="hero-product-local"><i /> ON DEVICE</span></div>
      <div className="hero-product-content">
        <aside className="hero-product-rail"><span>⌂</span><span>▤</span><span>✎</span><span>＋</span></aside>
        <div className="hero-product-paper">
          <div className="hero-product-meta">STUDY NOTES · CHAPTER 04 <span>01 / 12</span></div>
          <h3>Cell structure<br /><em>& function</em></h3>
          <p>The building blocks of living systems, organised into structures with specialised roles.</p>
          <div className="hero-cell-diagram"><div className="hero-cell"><span /><i /><b /></div><span className="hero-cell-label one">NUCLEUS</span><span className="hero-cell-label two">CELL MEMBRANE</span><svg viewBox="0 0 320 76" aria-hidden="true"><path d="M5 47 C35 8 57 75 88 42 S142 12 166 47 213 70 237 40 282 10 315 39" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" /></svg></div>
          <div className="hero-handwritten">Cell membrane controls what enters and leaves.</div>
          <div className="hero-paper-lines"><i /><i /><i /></div>
        </div>
      </div>
      <div className="hero-product-toolbar"><span>✎</span><span>▰</span><span>◌</span><span>⌫</span><i /><b /><b /><b /></div>
    </div>
    <div className="hero-floating-card hero-floating-one"><span className="hero-floating-icon">✎</span><span><strong>Write your way</strong><small>Tools for the page</small></span></div>
    <div className="hero-floating-card hero-floating-two"><span className="hero-check">✓</span><span><strong>Local-first</strong><small>Your notes, on your device</small></span></div>
    <p className="hero-product-caption">ILLUSTRATIVE WORKSPACE PREVIEW · NOT AN APP SCREENSHOT</p>
  </div>;
}

function SectionLabel({ children }: { children: ReactNode }) {
  return <span className="eyebrow"><i />{children}</span>;
}

export default function MotionHero() {
  return <main className="snotee-home">
    <section className="goodnotes-hero">
      <div className="goodnotes-hero-inner shell">
        <div className="goodnotes-hero-copy">
          <SectionLabel>YOUR OPEN DIGITAL NOTEBOOK</SectionLabel>
          <h1>Think on paper.<br /><em>Go further.</em></h1>
          <p className="goodnotes-hero-lead">A thoughtful space for handwriting, study notes, PDFs, and everyday ideas. Snotee is an open-source, local-first notebook built to keep your work in your hands.</p>
          <div className="goodnotes-hero-actions">
            <Link className="cta" href="/download">Get Snotee <Icon name="arrow" size={16} /></Link>
            <Link className="ghost-cta" href="/how-it-works">Explore the notebook <Icon name="arrow" size={16} /></Link>
          </div>
          <div className="goodnotes-hero-trust"><span><i /> Open source</span><span><i /> Offline-first workflow</span><span><i /> No mandatory account</span></div>
        </div>
        <WorkspacePreview />
      </div>
      <div className="goodnotes-hero-bottom shell"><span>WRITE · READ · ORGANISE · CREATE</span><span>OPEN SOURCE, BUILT IN THE OPEN</span></div>
    </section>

    <section className="goodnotes-intro shell">
      <div className="goodnotes-intro-kicker">A NOTEBOOK THAT<br />RESPECTS YOUR FLOW</div>
      <p>Some ideas need a sentence. Others need a sketch, a page of working, or a mark in the margin. Snotee brings those ways of thinking into one calm workspace.</p>
      <Link className="text-link" href="/features">Meet the features <span>↗</span></Link>
    </section>

    <section className="goodnotes-feature-section shell" id="features">
      <div className="goodnotes-section-heading">
        <div><SectionLabel>MADE FOR THE WAY YOU THINK</SectionLabel><h2 className="goodnotes-title">Everything you need<br />to <em>get it down.</em></h2></div>
        <p className="goodnotes-lead">A growing toolkit for writing, reading, and organising ideas—without turning your notebook into another complicated system.</p>
      </div>
      <div className="goodnotes-feature-grid">
        {features.map(([icon, title, body], index) => <article className="goodnotes-feature-card" key={title}>
          <div className="goodnotes-feature-top"><span className="goodnotes-feature-icon"><Icon name={icon} size={22} /></span><span>0{index + 1}</span></div>
          <h3>{title}</h3><p>{body}</p><Link href="/features" aria-label={"Learn more about " + title}>Explore feature <span>↗</span></Link>
        </article>)}
      </div>
      <p className="goodnotes-disclaimer">Feature availability and behaviour can vary by platform and release. Check the release notes before relying on a specific workflow.</p>
    </section>

    <section className="goodnotes-workflows">
      <div className="shell">
        <div className="goodnotes-section-heading">
          <div><SectionLabel>ONE NOTEBOOK, MANY WAYS TO THINK</SectionLabel><h2 className="goodnotes-title">Made for your<br /><em>everyday work.</em></h2></div>
          <p className="goodnotes-lead">Whether you are learning something new, reading a document, or following a passing thought, start with the page.</p>
        </div>
        <div className="goodnotes-workflow-grid">
          {workflows.map((workflow, index) => <article className={"goodnotes-workflow-card workflow-" + (index + 1)} key={workflow.number}>
            <div className="goodnotes-workflow-art" aria-hidden="true">
              <span className="workflow-art-label">{workflow.eyebrow} / {workflow.number}</span>
              {index === 0 ? <div className="workflow-study-paper"><small>CHAPTER NOTES</small><strong>Understand<br /><em>the why.</em></strong><span className="workflow-study-mark">↗</span><i /><i /><i /></div> : index === 1 ? <div className="workflow-pdf-paper"><small>READING / 02</small><strong>Read between<br />the lines.</strong><span className="workflow-highlight">A useful passage worth remembering.</span><i /><i /><i /><i /></div> : <div className="workflow-idea-paper"><small>IDEAS / 03</small><svg viewBox="0 0 340 180"><path d="M12 130 C42 10 85 170 120 75 S190 25 220 105 280 145 326 30" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" /><circle cx="120" cy="75" r="9" fill="none" stroke="currentColor" /></svg><strong>Follow the<br /><em>connection.</em></strong></div>}
            </div>
            <div className="goodnotes-workflow-copy"><span>{workflow.number} / {workflow.eyebrow}</span><h3>{workflow.title}</h3><p>{workflow.body}</p><div>{workflow.tags.map(tag => <small key={tag}>{tag}</small>)}</div></div>
          </article>)}
        </div>
      </div>
    </section>

    <div className="shell"><NotebookPlayground /></div>

    <section className="goodnotes-privacy">
      <div className="shell goodnotes-privacy-inner">
        <div className="goodnotes-privacy-art"><div className="privacy-orbit orbit-one" /><div className="privacy-orbit orbit-two" /><div className="privacy-lock">⌑</div><span>YOUR NOTES<br />YOUR DEVICE</span></div>
        <div className="goodnotes-privacy-copy"><SectionLabel>YOUR WORK STAYS YOURS</SectionLabel><h2 className="goodnotes-title">A notebook that<br /><em>puts you in control.</em></h2><p>Snotee is designed around local-first note storage. Core note-taking does not require a Snotee-hosted account, database, or always-on server. You choose how to keep and transfer your work.</p><ul><li>Notes stored locally on your device</li><li>No mandatory Snotee account for core note-taking</li><li>User-controlled encrypted .snote backup workflow</li><li>Open source code you can inspect</li></ul><Link className="text-link" href="/about-snotee">Understand the project <span>↗</span></Link></div>
      </div>
    </section>

    <section className="goodnotes-steps shell">
      <div className="goodnotes-section-heading"><div><SectionLabel>GET STARTED IN A FEW STEPS</SectionLabel><h2 className="goodnotes-title">Open a page.<br /><em>Find your flow.</em></h2></div><p className="goodnotes-lead">Start with the basics, then make the notebook your own as you discover the tools.</p></div>
      <div className="goodnotes-step-grid">
        {[["01","Choose your space","Install a published build for your platform and open a notebook or document."],["02","Write, type, annotate","Explore the writing surface and available tools on your device."],["03","Keep a safe copy","Use the backup workflow documented for your release and verify that it restores."]].map(([n,title,body]) => <article key={n}><span>{n}</span><h3>{title}</h3><p>{body}</p></article>)}
      </div>
    </section>

    <section className="goodnotes-open-source">
      <div className="shell goodnotes-open-source-inner"><div><SectionLabel>BUILT IN THE OPEN</SectionLabel><h2 className="goodnotes-title">Made by a community<br />that can <em>make it better.</em></h2><p>Snotee is an independent open-source project. Explore the source, follow development, report a problem, or contribute an improvement.</p></div><div className="goodnotes-open-source-actions"><a className="cta" href="https://github.com/shinuXcode/Snote" target="_blank" rel="noreferrer">Explore GitHub <Icon name="arrow" size={16} /></a><Link className="ghost-cta" href="/docs">Read the documentation</Link></div></div>
    </section>

    <section className="goodnotes-faq shell">
      <div><SectionLabel>GOOD TO KNOW</SectionLabel><h2 className="goodnotes-title">A few things<br /><em>you might ask.</em></h2><Link className="text-link" href="/faqs">Visit all FAQs <span>↗</span></Link></div>
      <div className="goodnotes-faq-list">
        <details><summary>Is Snotee free and open source?<span>+</span></summary><p>The repository is public and the project README identifies it as MIT-licensed. Review the current license and third-party notices for exact terms.</p></details>
        <details><summary>Can I use Snotee offline?<span>+</span></summary><p>Snotee is designed for local-first use. Core note-taking does not require a Snotee-hosted server or constant network access.</p></details>
        <details><summary>Is Snotee a complete Goodnotes replacement?<span>+</span></summary><p>Snotee is an independent project, not a claim of feature parity. Compare the current release and test your own handwriting, PDF, backup, and export workflows before switching.</p></details>
        <details><summary>Which platforms can I install it on?<span>+</span></summary><p>The project targets Android, iOS, Windows, macOS, Linux, and Web. Actual installable packages and signing status are listed on the current download page.</p></details>
      </div>
    </section>

    <section className="goodnotes-final-cta">
      <div className="shell goodnotes-final-cta-inner"><div><SectionLabel>YOUR NEXT IDEA STARTS HERE</SectionLabel><h2>Make space for<br /><em>better thinking.</em></h2><p>Try the latest published build. Keep your notes close, and your workflow yours.</p></div><div><Link className="cta" href="/download">Download Snotee <Icon name="arrow" size={16} /></Link><Link className="ghost-cta" href="/how-it-works">See how it works</Link></div></div>
    </section>
  </main>;
}
