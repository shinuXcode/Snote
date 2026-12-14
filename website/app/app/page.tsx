import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Snotee Web Notebook",
  description: "Open your Snotee notebook in the browser.",
  robots: { index: false, follow: false },
};

export default function SnoteeWebWorkspace() {
  return (
    <main
      aria-label="Snotee Web notebook workspace"
      style={{
        width: "100%",
        minHeight: "calc(100dvh - 78px)",
        background: "#171c18",
      }}
    >
      <iframe
        title="Snotee Web Notebook"
        src="/snotee-web/index.html"
        allow="clipboard-read; clipboard-write; fullscreen; camera"
        allowFullScreen
        referrerPolicy="strict-origin-when-cross-origin"
        style={{
          display: "block",
          width: "100%",
          height: "calc(100dvh - 78px)",
          minHeight: "620px",
          border: 0,
          background: "#171c18",
        }}
      />
    </main>
  );
}
