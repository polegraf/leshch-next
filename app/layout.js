import localFont from 'next/font/local';
import { GoogleAnalytics } from '@next/third-parties/google';
import WhatsAppButton from './WhatsAppButton';
import { getSettings } from '@/lib/db';
import CookieBanner from '@/components/CookieBanner';

// Метрики подогнаны под Helvetica Neue: та же высота прописных, базовая линия и высота строки,
// поэтому все fontSize / lineHeight / letterSpacing в компонентах остаются прежними.
const spaceGrotesk = localFont({
  src: './fonts/SpaceGrotesk-Variable.woff2',
  weight: '300 700',
  style: 'normal',
  display: 'swap',
  variable: '--font-space',
  adjustFontFallback: false,
  declarations: [
    { prop: 'size-adjust', value: '102%' },
    { prop: 'ascent-override', value: '95.6%' },
    { prop: 'descent-override', value: '21.3%' },
    { prop: 'line-gap-override', value: '0%' },
  ],
});

export async function generateMetadata() {
  const seo = await getSettings();
  return {
    title: seo?.metaTitle || 'Portfolio — Designer & Art Director',
    description: seo?.metaDesc || 'Designer and art director. Visual systems, brand identities, editorial content.',
    openGraph: {
      title: seo?.metaTitle || 'Portfolio — Designer & Art Director',
      description: seo?.metaDesc || '',
      images: seo?.ogImage ? [{ url: seo.ogImage }] : [],
      type: 'website',
    },
    twitter: {
      card: 'summary_large_image',
      title: seo?.metaTitle || '',
      description: seo?.metaDesc || '',
      images: seo?.ogImage ? [seo.ogImage] : [],
    },
  };
}

export default function RootLayout({ children }) {
  return (
    <html lang="en" className={spaceGrotesk.variable}>
      <head>
    <meta charSet="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
      </head>
      <body style={{ margin: 0, background: '#000', color: '#fff', fontFamily: "var(--font-space), 'Helvetica Neue', Helvetica, Arial, sans-serif" }}>
        {children}
        <CookieBanner />
            <GoogleAnalytics gaId="G-4MYGT2TVRJ" />
        <WhatsAppButton />
      </body>
    </html>
  );
}
