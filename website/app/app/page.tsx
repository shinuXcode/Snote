import { redirect } from "next/navigation";

// Flutter Web is already built as a standalone document at this path.
// Serving it as the top-level page avoids a nested iframe, which can leave
// Flutter's renderer blank when browser storage, focus, or engine startup is
// constrained by the embedding page.
export default function SnoteeWebWorkspace() {
  redirect("/snotee-web/index.html");
}
