/**
 * Every page of the admin host, its sign-in among them, drawn in the admin area's look, which
 * `styles/admin.css` gives a document holding `data-admin` (ADR 0281).
 */
export default function AdminRootLayout({ children }: LayoutProps<"/admin">) {
  return (
    <div data-admin className="contents">
      {children}
    </div>
  );
}
