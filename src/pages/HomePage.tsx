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
  ShoppingBag,
  Building2,
  HandCoins,
  LayoutGrid,
  ClipboardList,
  ReceiptText,
  UserPlus,
  ShoppingCart,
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

      {/* 2. Catégories — carousel photo snap (mobile) / grille 4 architecturale (desktop) */}
      {categories.length > 0 && (
        <RevealSection className="home-categories-section" aria-label="Nos catégories" variant="up" stagger={55}>
          <div className="container">
            <div className="home-section-header">
              <div>
                <span className="home-section-kicker">Catalogue en Gros</span>
                <h2 className="home-section-title">Nos Rayons</h2>
                <p className="home-section-subtitle">
                  Fruits, légumes et herbes aromatiques, organisés par rayon pour vos achats professionnels.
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
                          Voir les produits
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
              <span className="home-section-kicker">Catalogue CHR</span>
              <h2 className="home-popular-title">Nos Produits</h2>
              <p className="home-popular-sub">
                Les fruits, légumes et herbes aromatiques disponibles dans notre catalogue en gros.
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

      {/* 4. Pourquoi choisir Thamara — Ce que la plateforme offre */}
      <RevealSection className="home-advantages-section" aria-label="Ce que la plateforme offre" variant="up" stagger={50}>
        <div className="container">
          <div className="home-section-header">
            <div>
              <span className="home-section-kicker">Avantages Pro</span>
              <h2 className="home-section-title">Pourquoi les CHR choisissent Thamara</h2>
              <p className="home-section-subtitle">
                Tout ce qu&apos;il faut pour acheter en gros simplement : catalogue clair, commandes en ligne et facturation professionnelle.
              </p>
            </div>
          </div>

          <div className="home-advantages-grid">
            <RevealChild>
              <div className="advantage-card">
                <div className="advantage-icon-wrap amber">
                  <HandCoins size={21} strokeWidth={2} />
                </div>
                <h3 className="advantage-title">Prix de Gros en MAD</h3>
                <p className="advantage-desc">
                  Consultez les prix de gros avant de commander — tout est affiché en dirham marocain (MAD), en toute transparence.
                </p>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="advantage-card">
                <div className="advantage-icon-wrap primary">
                  <LayoutGrid size={21} strokeWidth={2} />
                </div>
                <h3 className="advantage-title">Catalogue par Rayons</h3>
                <p className="advantage-desc">
                  Fruits, légumes et herbes aromatiques organisés par rayon pour retrouver vos références rapidement.
                </p>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="advantage-card">
                <div className="advantage-icon-wrap primary">
                  <ClipboardList size={21} strokeWidth={2} />
                </div>
                <h3 className="advantage-title">Commandes en Ligne</h3>
                <p className="advantage-desc">
                  Constituez votre panier et passez commande à tout moment, depuis votre mobile ou votre ordinateur.
                </p>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="advantage-card">
                <div className="advantage-icon-wrap amber">
                  <ReceiptText size={21} strokeWidth={2} />
                </div>
                <h3 className="advantage-title">Facturation &amp; Suivi</h3>
                <p className="advantage-desc">
                  Factures et relevés détaillés disponibles dans votre espace professionnel, à tout moment.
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
                De l&apos;inscription à la commande validée, un processus simple pour les professionnels.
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
                  <ShoppingCart size={22} strokeWidth={2} />
                </span>
                <div>
                  <h3 className="step-title">Remplissez votre panier</h3>
                  <p className="step-desc">
                    Parcourez le catalogue en gros et ajoutez les références dont votre établissement a besoin.
                  </p>
                </div>
              </div>
            </RevealChild>

            <RevealChild>
              <div className="step-card">
                <span className="step-num">
                  <ClipboardCheck size={22} strokeWidth={2} />
                </span>
                <div>
                  <h3 className="step-title">Validez votre commande</h3>
                  <p className="step-desc">
                    Confirmez votre commande et suivez-la depuis votre espace professionnel.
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
              <Building2 size={15} />
              Plateforme B2B pour professionnels CHR
            </span>
            <h2 className="home-cta-title">Prêt à commander en gros ?</h2>
            <p className="home-cta-sub">
              Créez votre compte professionnel, parcourez le catalogue en gros et passez vos
              commandes en ligne — avec facturation professionnelle.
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
