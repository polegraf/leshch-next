'use client';
import { useEffect, useRef, useState } from 'react';

// Постер лежит в R2 рядом с видео: 1779...abc.mp4 -> 1779...abc.poster.jpg
export function posterFor(src) {
  if (!src || typeof src !== 'string') return undefined;
  if (!/\.(mp4|mov|webm|m4v)(\?.*)?$/i.test(src)) return undefined;
  return src.replace(/\.(mp4|mov|webm|m4v)(\?.*)?$/i, '.poster.jpg');
}

// Видео не качается, пока не подъедет к экрану; уходит с экрана — пауза.
// До загрузки виден постер (первый кадр), поэтому подмена незаметна.
export default function LazyVideo({ src, poster, eager = false, controls = false, autoPlay = true, style, ...rest }) {
  const ref = useRef(null);
  const [active, setActive] = useState(eager);
  const posterSrc = poster || posterFor(src);

  useEffect(() => {
    const el = ref.current;
    if (!el || typeof IntersectionObserver === 'undefined') { setActive(true); return; }
    const saveData = typeof navigator !== 'undefined' && navigator.connection && navigator.connection.saveData;
    const obs = new IntersectionObserver(([e]) => {
      if (e.isIntersecting) {
        setActive(true);
        if (autoPlay && !controls && !saveData) {
          const p = el.play();
          if (p && p.catch) p.catch(() => {});
        }
      } else if (!el.paused) {
        el.pause();
      }
    }, { rootMargin: '400px 0px' });
    obs.observe(el);
    return () => obs.disconnect();
  }, [autoPlay, controls]);

  return (
    <video
      ref={ref}
      src={active ? src : undefined}
      poster={posterSrc}
      preload={active ? (controls ? 'metadata' : 'auto') : 'none'}
      muted={!controls}
      loop={!controls}
      playsInline
      controls={controls}
      autoPlay={autoPlay && !controls && active}
      style={style}
      {...rest}
    />
  );
}
