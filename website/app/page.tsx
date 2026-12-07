import type { Metadata } from "next";
import MotionHero from "../components/MotionHero";

export const metadata: Metadata = {
  title: "Snotee — Your Open-Source Digital Notebook",
  description: "Meet Snotee: an open-source, local-first digital notebook for handwriting, study notes, PDF reading and annotation, and everyday ideas. Explore the features and download a published build.",
  alternates: { canonical: "https://snotee.vercel.app/" },
  openGraph: {
    title: "Snotee — Think on paper. Go further.",
    description: "A thoughtful, open-source workspace for handwriting, study notes, PDFs, and everyday ideas. Your notes, on your device.",
    url: "https://snotee.vercel.app/",
    type: "website",
    images: [{ url: "/snote-logo.png", width: 512, height: 512, alt: "Snotee open-source digital notebook" }]
  },
  twitter: {
    card: "summary_large_image",
    title: "Snotee — Think on paper. Go further.",
    description: "An open-source, local-first digital notebook for handwriting, PDFs, and ideas.",
    images: ["/snote-logo.png"]
  }
};

export default function Home() {
  return <MotionHero />;
}
