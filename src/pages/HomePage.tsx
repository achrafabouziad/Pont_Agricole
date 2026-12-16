import React, { useState, useEffect } from 'react';
import { Hero } from '../components/Hero';
import { ProductCard } from '../components/ProductCard';
import { store } from '../services/store';
import { Category, Product, CartItem } from '../types';
import { RevealSection, RevealChild } from '../hooks/useScrollReveal';
import {
  ArrowRight,
  Store,
  ClipboardCheck,
  MoonStar,
  ShoppingBag,
  Truck,
  Award,
  CheckCircle,
  Clock,
  HandCoins,
  Sprout,
  ClipboardList,
  UserPlus,
  CalendarCheck,
  PackageCheck,
} from 'lucide-react';

interface HomePageProps {
  onNavigate: (page: string) => void;
  onSelectCategory?: (categoryId: string) => void;
  onOpenCart: () => void;
}

const FALLBACK_IMG =
  'https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=800&q=80';

export const HomePage: React.FC<HomePageProps> = ({ onNavigate, onSelectCategory, onOpenCart }) => {
  const [popularProducts, setPopularProducts] = useState<Product[]>(() => store.getProductsSync().slice(0, 8));
  const [categories, setCategories] = useState<Category[]>([]);
  const [cart, setCart] = useState<CartItem[]>(store.getCart());

  useEffect(() => {
    store.getProducts().then((prods) => {
      setPopularProducts(prods.slice(0, 8));
    });
    store.getCategories().then((cats) => {
      setCategories(cats.filter((c) => c.isActive));
    });

    const unsub = store.subscribe(() => {
      store.getProducts().then((prods) => {
        setPopularProducts(prods.slice(0, 8));
      });
      store.getCategories().then((cats) => {
        setCategories(cats.filter((c) => c.isActive));
      });
      setCart([...store.getCart()]);
    });
    return unsub;
  }, []);

  const handleAddToCart = (product: Product, quantity: number) => {
    store.addToCart(product, quantity);
  };

  return (
    <div>
      {/* 1. Hero Section */}
      <Hero
        onExploreCatalog={() => onNavigate('catalog')}
        onCreateAccount={() => onNavigate('auth')}
      />

      {/* 2. Chiffres Clés — Crédibilité B2B (Trust Bar) */}
      <RevealSection as="div" className="home-stats-section" variant="up" stagger={40}>
        <div className="container">
          <div className="home-stats-grid">
            <div className="home-stat-card">
              <div className="home-stat-icon">
                <Truck size={20} strokeWidth={2} />
              </div>
              <div className="home-stat-body">
                <span className="home-stat-val">24h</span>
                <span className="home-stat-label">Livraison dès 07h00</span>
              </div>
            </div>

            <div className="home-stat-card">
              <div className="home-stat-icon">
                <Award size={20} strokeWidth={2} />
              </div>
              <div className="home-stat-body">
                <span className="home-stat-val">100%</span>
                <span className="home-stat-label">Sélection Primeur CHR</span>
              </div>
            </div>

            <div className="home-stat-card">
              <div className="home-stat-icon">
                <CheckCircle size={20} strokeWidth={2} />
              </div>
              <div className="home-stat-body">
                <span className="home-stat-val">6</span>
                <span className="home-stat-label">Zones de livraison au Maroc</span>
              </div>
            </div>

            <div className="home-stat-card">
              <div className="home-stat-icon">
                <Clock size={20} strokeWidth={2} />
              </div>
              <div className="home-stat-body">
                <span className="home-stat-val">21h00</span>
                <span className="home-stat-label">Clôture des commandes</span>
              </div>
            </div>
          </div>
        </div>
      </RevealSection>

      {/* 2. Catégories — carousel photo snap (mobile) / grille 4 architecturale (desktop) */}
      {categories.length > 0 && (
        <RevealSection className="home-categories-section" aria-label="Nos catégories" variant="up" stagger={55}>
          <div className="container">
            <div className="home-section-header">
              <div>
                <span className="home-section-kicker">Mercuriale Fraîche</span>
                <h2 className="home-section-title">Nos Rayons du Jour</h2>
                <p className="home-section-subtitle">
                  Le meilleur du carreau, rayon par rayon — sélectionné chaque nuit.
                </p>
              </div>
              <button
                type="button"
                onClick={() => onNavigate('categories')}
                className="btn btn-outline btn-sm home-see-all-btn"
              >
                <span>Tous les rayons</span>
                <ArrowRight size={15} />
              </button>
            </div>

            {/* Desktop grid */}
            <div className="desktop-categories-wrapper">
              <div className="desktop-categories-grid">
                {categories.map((cat) => (
                  <RevealChild key={cat.id}>
                    <div
                      className="category-card-home"
                      onClick={() => {
                        onSelectCategory?.(cat.id);
                        onNavigate('catalog');
                      }}
                      role="button"
                      tabIndex={0}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter' || e.key === ' ') {
                          onSelectCategory?.(cat.id);
                          onNavigate('catalog');
                        }
                      }}
                    >
                      <img
                        className="cat-card-img"
                        src={cat.imageUrl}
                        alt={cat.name}
                        loading="lazy"
                        onError={(e) => {
                          (e.target as HTMLImageElement).src = FALLBACK_IMG;
                        }}
                      />
                      <div className="cat-card-body">
                        <h3 className="cat-card-name">{cat.name}</h3>
                        <span className="cat-card-link">
                          Voir les arrivages
                          <ArrowRight size={14} />
                        </span>
                      </div>
                    </div>
                  </RevealChild>
                ))}
              </div>
            </div>

            {/* Mobile visual horizontal snap rail */}
            <div className="mobile-categories-rail">
              {categories.map((cat) => (
                <button
                  key={cat.id}
                  type="button"
                  className="mobile-cat-photo-card"
                  onClick={() => {
                    onSelectCategory?.(cat.id);
                    onNavigate('catalog');
                  }}
                >
                  <img
                    className="mobile-cat-photo-img"
                    src={cat.imageUrl}
                    alt={cat.name}
                    loading="lazy"
                    onError={(e) => {
                      (e.target as HTMLImageElement).src = FALLBACK_IMG;
                    }}
                  />
                  <div className="mobile-cat-photo-overlay">
                    <span className="mobile-cat-photo-name">{cat.name}</span>
                    <span className="mobile-cat-photo-arrow">
                      <ArrowRight size={12} strokeWidth={2.5} />
                    </span>
                  </div>
                </button>
              ))}
            </div>
          </div>
        </RevealSection>
      )}

      {/* 3. Produits Populaires */}
      <RevealSection className="home-popular-section" variant="up" stagger={45}>
        <div className="container">
          <div className="home-popular-header">
            <div>
              <span className="home-section-kicker">Sélection CHR</span>
              <h2 className="home-popular-title">Produits Populaires</h2>
              <p className="home-popular-sub">
                Les références les plus commandées par nos clients CHR cette semaine.
              </p>
            </div>
            <button
              onClick={() => onNavigate('catalog')}
              className="btn btn-outline btn-sm home-see-all-btn"
            >
              <span>Tout voir</span>
              <ArrowRight size={15} />
            </button>
          </div>

          <div className="modern-products-grid">
            {popularProducts.map((product) => (
              <RevealChild key={product.id}>
                <ProductCard
                  product={product}
                  onAddToCart={handleAddToCart}
                />
              </RevealChild>
            ))}
          </div>
        </div>
      </RevealSection>

      {/* 4. Pourquoi choisir Thamara — Engagements B2B */}
      <RevealSection className="home-advantages-section" aria-label="Pourquoi choisir Thamara" variant="up" stagger={50}>
        <div className="container">
          <div className="home-section-header">
            <div>
              <span className="home-section-kicker">Engagements Pro</span>
              <h2 className="home-section-title">Pourquoi les CHR choisissent Thamara</h2>
              <p className="home-section-subtitle">
                Une chaîne d&apos;approvisionnement pensée pour les cuisines professionnelles — du carreau de la halle jusqu&apos;à votre échoppe.
              </p>
            </div>
          </div>

          <div className="home-advantages-grid">
            <RevealChild>
              <div className="advantage-card">
                <div className="advantage-icon-wrap amber">
                  <HandCoins size={21} strokeWidth={2} />
                </div>
                <h3 className="advantage-title">Prix de gros directs</h3>
                <p className="advantage-desc">
                  Les tarifs du carreau du Marché de Gros, sans marge d&apos;intermédiaire. Facturation claire et stable en Dirham (MAD).
                </p>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="advantage-card">
                <div className="advantage-icon-wrap primary">
                  <Sprout size={21} strokeWidth={2} />
                </div>
                <h3 className="advantage-title">Fraîcheur de nuit</h3>
                <p className="advantage-desc">
                  Sélection, tri et calibrage chaque nuit au carreau pour des arrivages du lendemain — la fraîcheur que vos cuisines exigent.
                </p>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="advantage-card">
                <div className="advantage-icon-wrap primary">
                  <Truck size={21} strokeWidth={2} />
                </div>
                <h3 className="advantage-title">Livraison matinale CHR</h3>
                <p className="advantage-desc">
                  Livraison avant l&apos;ouverture de vos cuisines, dans 6 zones de couverture au Maroc — Casablanca à Agadir.
                </p>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="advantage-card">
                <div className="advantage-icon-wrap amber">
                  <ClipboardList size={21} strokeWidth={2} />
                </div>
                <h3 className="advantage-title">Commandes sans friction</h3>
                <p className="advantage-desc">
                  Panier simple, suivi de vos commandes en temps réel et facturation avec relevés détaillés pour votre comptabilité.
                </p>
              </div>
            </RevealChild>
          </div>
        </div>
      </RevealSection>

      {/* 5. Commander en 3 étapes */}
      <RevealSection className="home-steps-section" aria-label="Commander en 3 étapes" variant="up" stagger={60}>
        <div className="container">
          <div className="home-section-header">
            <div>
              <span className="home-section-kicker">Mode d&apos;emploi</span>
              <h2 className="home-section-title">Commander en 3 étapes</h2>
              <p className="home-section-subtitle">
                De l&apos;inscription à la livraison devant votre cuisine, un processus rodé pour les professionnels.
              </p>
            </div>
          </div>

          <div className="home-steps-grid">
            <RevealChild>
              <div className="step-card">
                <span className="step-num">
                  <UserPlus size={22} strokeWidth={2} />
                </span>
                <div>
                  <h3 className="step-title">Créez votre compte CHR</h3>
                  <p className="step-desc">
                    Inscription gratuite, réservée aux restaurants, hôtels, cafés et traiteurs au Maroc.
                  </p>
                </div>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="step-card">
                <span className="step-num">
                  <CalendarCheck size={22} strokeWidth={2} />
                </span>
                <div>
                  <h3 className="step-title">Commandez avant 21h00</h3>
                  <p className="step-desc">
                    Sélectionnez les arrivages du jour au prix de gros — votre commande est préparée pendant la nuit.
                  </p>
                </div>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="step-card">
                <span className="step-num">
                  <PackageCheck size={22} strokeWidth={2} />
                </span>
                <div>
                  <h3 className="step-title">Recevez avant 07h00</h3>
                  <p className="step-desc">
                    Livraison matinale directement dans votre cuisine, avec facture et relevé détaillés.
                  </p>
                </div>
              </div>
            </RevealChild>
          </div>
        </div>
      </RevealSection>

      {/* 6. Bande CTA finale */}
      <RevealSection className="home-cta-band" variant="scale" duration={600}>
        <div className="container">
          <div className="home-cta-card">
            <span className="home-cta-kicker">
              <MoonStar size={15} />
              Arrivages du lendemain — commande ce soir
            </span>
            <h2 className="home-cta-title">Prêt à approvisionner vos cuisines ?</h2>
            <p className="home-cta-sub">
              Rejoignez les cafés, restaurants et hôtels qui s&apos;approvisionnent en primeurs frais
              au meilleur prix de gros — sans intermédiaire, sans mauvaise surprise.
            </p>
            <div className="home-cta-actions">
              <button
                type="button"
                className="btn btn-lg home-cta-btn-primary"
                onClick={() => onNavigate('auth')}
              >
                <ClipboardCheck size={18} />
                <span>Créer un compte gratuit</span>
              </button>
              <button
                type="button"
                className="btn btn-lg home-cta-btn-ghost"
                onClick={() => onNavigate('catalog')}
              >
                <Store size={18} />
                <span>Voir le catalogue</span>
                <ArrowRight size={16} />
              </button>
            </div>
          </div>
        </div>
      </RevealSection>

      {/* Floating Bottom Cart Bar for Seamless Multi-Product Grouped Ordering */}
      {cart.length > 0 && (
        <div className="floating-cart-bar-wrap">
          <button
            type="button"
            onClick={onOpenCart}
            className="floating-cart-btn"
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '0.65rem' }}>
              <div className="floating-cart-pill-count">
                <ShoppingBag size={15} />
                <span>{cart.reduce((s, i) => s + i.quantity, 0)}</span>
              </div>
              <span style={{ fontWeight: 700 }}>
                {cart.length} produit{cart.length > 1 ? 's' : ''} au panier
              </span>
            </div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '0.65rem' }}>
              <span style={{ fontSize: '1rem', fontWeight: 900, letterSpacing: '-0.02em' }}>
                {cart.reduce((s, i) => s + i.product.price * i.quantity, 0).toFixed(2)} DH
              </span>
              <span className="floating-cart-action-chip">
                Commander <ArrowRight size={13} strokeWidth={2.5} />
              </span>
            </div>
          </button>
        </div>
      )}
    </div>
  );
};
