import React from 'react';
import { ArrowRight, Store, HandCoins, ClipboardList, FileText } from 'lucide-react';
import { RevealSection, RevealChild } from '../hooks/useScrollReveal';

interface HeroProps {
  onExploreCatalog: () => void;
  onCreateAccount: () => void;
}

export const Hero: React.FC<HeroProps> = ({ onExploreCatalog, onCreateAccount }) => {
  return (
    <section className="hero-banner-section">
      <div className="container">
        <RevealSection as="div" variant="scale" duration={660}>
          <div className="hero-banner-card">
            {/* Authentic Produce Photography Layer */}
            <div className="hero-banner-bg" />
            <div className="hero-banner-overlay" />
            <div className="hero-banner-glow" aria-hidden="true" />

            <div className="hero-banner-content">
              {/* B2B Platform Badge */}
              <div className="hero-live-badge">
                <span className="hero-pulse-dot" />
                <span>Plateforme B2B • Fruits &amp; Légumes en Gros</span>
              </div>

              {/* Editorial Main Title */}
              <h1 className="hero-banner-title">
                Fruits, Légumes &amp; Herbes en Gros pour la Restauration
              </h1>

              {/* Authentic B2B Subtitle */}
              <p className="hero-banner-sub">
                La plateforme B2B des fruits et légumes en gros pour les Cafés, Restaurants
                et Hôtels au Maroc — catalogue clair et commandes en ligne.
              </p>

              {/* Action Buttons */}
              <div className="hero-banner-cta-wrap">
                <button
                  type="button"
                  onClick={onExploreCatalog}
                  className="hero-banner-btn"
                >
                  <span>Consulter le Catalogue &amp; Prix du Jour</span>
                  <ArrowRight size={17} className="hero-btn-arrow" />
                </button>
                <button
                  type="button"
                  onClick={onCreateAccount}
                  className="hero-banner-btn-ghost"
                >
                  <span>Ouvrir un compte CHR</span>
                </button>
              </div>
            </div>
          </div>
        </RevealSection>

        {/* Platform Capabilities Strip (honest, feature-based) */}
        <RevealSection as="div" className="hero-trust-strip" variant="up" stagger={65}>
          <RevealChild className="hero-trust-item">
            <div className="hero-trust-icon-box">
              <Store size={17} />
            </div>
            <div className="hero-trust-text">
              <span className="hero-trust-title">Catalogue en Gros</span>
              <span className="hero-trust-desc">Fruits, légumes &amp; herbes</span>
            </div>
          </RevealChild>

          <RevealChild className="hero-trust-item">
            <div className="hero-trust-icon-box">
              <HandCoins size={17} />
            </div>
            <div className="hero-trust-text">
              <span className="hero-trust-title">Prix en MAD</span>
              <span className="hero-trust-desc">Tarifs de gros transparents</span>
            </div>
          </RevealChild>

          <RevealChild className="hero-trust-item">
            <div className="hero-trust-icon-box">
              <ClipboardList size={17} />
            </div>
            <div className="hero-trust-text">
              <span className="hero-trust-title">Commandes en Ligne</span>
              <span className="hero-trust-desc">Panier &amp; suivi de commande</span>
            </div>
          </RevealChild>

          <RevealChild className="hero-trust-item">
            <div className="hero-trust-icon-box">
              <FileText size={17} />
            </div>
            <div className="hero-trust-text">
              <span className="hero-trust-title">Facturation Pro</span>
              <span className="hero-trust-desc">Factures &amp; relevés détaillés</span>
            </div>
          </RevealChild>
        </RevealSection>
      </div>
    </section>
  );
};
