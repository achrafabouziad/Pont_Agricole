import React from 'react';
import { ArrowRight, Clock, ShieldCheck, Store, FileText, HandCoins, Truck, ReceiptText } from 'lucide-react';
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
              {/* Live Wholesale Badge */}
              <div className="hero-live-badge">
                <span className="hero-pulse-dot" />
                <span>Arrivages du jour • Marché de Gros Casablanca</span>
              </div>

              {/* Editorial Main Title */}
              <h1 className="hero-banner-title">
                Fruits, Légumes &amp; Herbes Fraîches pour la Restauration
              </h1>

              {/* Authentic B2B Subtitle */}
              <p className="hero-banner-sub">
                Approvisionnement direct de la Halle aux Primeurs pour Cafés, Restaurants et Hôtels au Maroc.
                Sélectionné chaque nuit au carreau pour la fraîcheur de vos cuisines.
              </p>

              {/* Professional B2B Service Pills */}
              <div className="hero-feature-pills">
                <span className="hero-feat-chip">
                  <HandCoins size={13} className="hero-feat-icon" />
                  Prix carreau sans intermédiaire
                </span>
                <span className="hero-feat-chip">
                  <Truck size={13} className="hero-feat-icon" />
                  Livraison avant 07h00
                </span>
                <span className="hero-feat-chip">
                  <ReceiptText size={13} className="hero-feat-icon" />
                  Facturation ICE en MAD
                </span>
              </div>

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

        {/* High-End Wholesale Trust & Guarantees Strip */}
        <RevealSection as="div" className="hero-trust-strip" variant="up" stagger={65}>
          <RevealChild className="hero-trust-item">
            <div className="hero-trust-icon-box">
              <Clock size={17} />
            </div>
            <div className="hero-trust-text">
              <span className="hero-trust-title">Commande avant minuit</span>
              <span className="hero-trust-desc">Préparation de nuit au carreau</span>
            </div>
          </RevealChild>

          <RevealChild className="hero-trust-item">
            <div className="hero-trust-icon-box">
              <Store size={17} />
            </div>
            <div className="hero-trust-text">
              <span className="hero-trust-title">Prix Grossiste Direct</span>
              <span className="hero-trust-desc">Tarifs carreau sans intermédiaire</span>
            </div>
          </RevealChild>

          <RevealChild className="hero-trust-item">
            <div className="hero-trust-icon-box">
              <ShieldCheck size={17} />
            </div>
            <div className="hero-trust-text">
              <span className="hero-trust-title">Sélection Primeur</span>
              <span className="hero-trust-desc">Tri &amp; calibrage CHR garanti</span>
            </div>
          </RevealChild>

          <RevealChild className="hero-trust-item">
            <div className="hero-trust-icon-box">
              <FileText size={17} />
            </div>
            <div className="hero-trust-text">
              <span className="hero-trust-title">Facturation &amp; ICE</span>
              <span className="hero-trust-desc">Tarifs transparents en MAD</span>
            </div>
          </RevealChild>
        </RevealSection>
      </div>
    </section>
  );
};
