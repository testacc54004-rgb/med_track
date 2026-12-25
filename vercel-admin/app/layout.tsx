import './globals.css';
import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: 'MedTrack Admin',
  description: 'Customers, products & pending udhaar overview',
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}