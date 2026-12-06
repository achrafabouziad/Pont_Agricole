import {
  useEffect,
  useRef,
  useState,
  createElement,
  type ReactNode,
  type ElementType,
  type CSSProperties,
} from 'react';

interface RevealOptions {
  threshold?: number;
  rootMargin?: string;
  once?: boolean;
  stagger?: number;
  variant?: 'up' | 'scale' | 'fade' | 'left' | 'right';
  duration?: number;
}

const DEFAULT_OPTIONS: Required<RevealOptions> = {
  threshold: 0.05,
  rootMargin: '0px 0px -24px 0px',
  once: true,
  stagger: 65,
  variant: 'up',
  duration: 620,
};

/**
 * IntersectionObserver-powered scroll reveal hook designed with Qwen for Thamara.
 * Includes a reduced-motion bypass and a safety timer so elements never stay hidden.
 */
export function useScrollReveal<T extends HTMLElement = HTMLDivElement>(
  options?: RevealOptions
) {
  const ref = useRef<T | null>(null);
  const [isVisible, setIsVisible] = useState(false);

  const threshold = options?.threshold ?? DEFAULT_OPTIONS.threshold;
  const rootMargin = options?.rootMargin ?? DEFAULT_OPTIONS.rootMargin;
  const once = options?.once ?? DEFAULT_OPTIONS.once;
  const stagger = options?.stagger ?? DEFAULT_OPTIONS.stagger;
  const variant = options?.variant ?? DEFAULT_OPTIONS.variant;
  const duration = options?.duration ?? DEFAULT_OPTIONS.duration;

  useEffect(() => {
    const el = ref.current;
    if (!el) return;

    const revealNow = () => {
      el.setAttribute('data-reveal-state', 'visible');
      setIsVisible(true);
    };

    const prefersReduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (prefersReduced || typeof IntersectionObserver === 'undefined') {
      revealNow();
      return;
    }

    el.setAttribute('data-reveal', variant);
    el.style.setProperty('--reveal-duration', `${duration}ms`);

    const children = el.querySelectorAll<HTMLElement>('[data-reveal-child]');
    children.forEach((child, index) => {
      child.style.setProperty('--reveal-delay', `${Math.min(index, 12) * stagger}ms`);
    });

    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            revealNow();
            if (once) {
              observer.unobserve(el);
              observer.disconnect();
            }
          } else if (!once) {
            el.setAttribute('data-reveal-state', 'hidden');
            setIsVisible(false);
          }
        }
      },
      { threshold, rootMargin }
    );

    observer.observe(el);

    // Safety check if already near/inside viewport on mount
    const rect = el.getBoundingClientRect();
    if (rect.top < window.innerHeight * 0.98) {
      requestAnimationFrame(revealNow);
    }

    return () => {
      observer.disconnect();
    };
  }, [threshold, rootMargin, once, stagger, variant, duration]);

  return { ref, isVisible };
}

interface RevealSectionProps {
  children: ReactNode;
  as?: ElementType;
  className?: string;
  variant?: RevealOptions['variant'];
  stagger?: number;
  duration?: number;
  once?: boolean;
  style?: CSSProperties;
  'aria-label'?: string;
}

export function RevealSection({
  children,
  as: Tag = 'section',
  className = '',
  variant = 'up',
  stagger = 65,
  duration = 620,
  once = true,
  style,
  'aria-label': ariaLabel,
}: RevealSectionProps) {
  const { ref } = useScrollReveal<HTMLElement>({ variant, stagger, duration, once });

  return createElement(
    Tag,
    {
      ref,
      className: `reveal-container ${className}`.trim(),
      style,
      'aria-label': ariaLabel,
    },
    children
  );
}

interface RevealChildProps {
  children: ReactNode;
  as?: ElementType;
  className?: string;
  style?: CSSProperties;
}

export function RevealChild({ children, as: Tag = 'div', className = '', style }: RevealChildProps) {
  return createElement(
    Tag,
    {
      'data-reveal-child': '',
      className: `reveal-child ${className}`.trim(),
      style,
    },
    children
  );
}
