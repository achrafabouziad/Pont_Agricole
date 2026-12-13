import React, { useState, useEffect, useCallback } from 'react';
import { ArrowUpRight } from 'lucide-react';

interface BackToTopProps {
  threshold?: number;
}

export const BackToTop: React.FC<BackToTopProps> = ({ threshold = 300 }) => {
  const [visible, setVisible] = useState<boolean>(false);

  const handleScroll = useCallback(() => {
    setVisible(window.scrollY > threshold);
  }, [threshold]);

  useEffect(() => {
    window.addEventListener('scroll', handleScroll, { passive: true });
    handleScroll();
    return () => window.removeEventListener('scroll', handleScroll);
  }, [handleScroll]);

  const scrollToTop = () => {
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  if (!visible) return null;

  return (
    <button
      type="button"
      onClick={scrollToTop}
      className="back-to-top"
      aria-label="Revenir en haut de la page"
    >
      <ArrowUpRight size={20} />
      <span className="back-to-top-label">Haut de page</span>
    </button>
  );
};
