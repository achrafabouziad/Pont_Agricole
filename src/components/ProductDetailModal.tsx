import React, { useState, useEffect, useCallback } from 'react';
import { X, Heart, Minus, Plus, ShoppingCart, Check, MapPin, Package, Tag, AlertCircle } from 'lucide-react';
import { Product } from '../types';
import { store } from '../services/store';

const FALLBACK_IMG =
  'https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=800&q=80';

interface ProductDetailModalProps {
  product: Product;
  onAddToCart: (product: Product, quantity: number) => void;
  onClose: () => void;
}

/**
 * Fiche produit détaillée (Product Detail Modal)
 - Photo, description, prix par unité, quantité minimum, origine, disponibilité
 - Sélecteur de quantité respecting la commande minimum
 - Respecte l'identité visuelle Thamara (vert agricole / blanc / gris foncé)
 */
export const ProductDetailModal: React.FC<ProductDetailModalProps> = ({
  product,
  onAddToCart,
  onClose,
}) => {
  const minQty = Math.max(1, Number(product.minimumQuantity) || 1);
  const initialCartQty = store.getCart().find((i) => i.product.id === product.id)?.quantity ?? 0;
  const [qty, setQty] = useState<number>(Math.max(minQty, initialCartQty));
  const [isFav, setIsFav] = useState<boolean>(store.isFavorite(product.id));
  const [added, setAdded] = useState<boolean>(false);

  // Fermeture au clavier (Échap)
  const handleKeyDown = useCallback(
    (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    },
    [onClose]
  );

  useEffect(() => {
    window.addEventListener('keydown', handleKeyDown);
    // Empêche le scroll de l'arrière-plan tant que la fiche est ouverte
    const previousOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      window.removeEventListener('keydown', handleKeyDown);
      document.body.style.overflow = previousOverflow;
    };
  }, [handleKeyDown]);

  const handleDecrement = () => setQty((q) => Math.max(minQty, q - 1));
  const handleIncrement = () => setQty((q) => q + 1);

  const handleToggleFav = () => {
    const updated = store.toggleFavorite(product.id);
    setIsFav(updated);
  };

  const handleAdd = () => {
    if (!product.isAvailable) return;
    onAddToCart(product, qty);
    setAdded(true);
    setTimeout(() => onClose(), 750);
  };

  const total = product.price * qty;

  return (
    <div
      className="pdm-overlay"
      onClick={onClose}
      role="dialog"
      aria-modal="true"
      aria-label={`Fiche produit — ${product.name}`}
    >
      <div className="pdm-card" onClick={(e) => e.stopPropagation()}>
        {/* Bouton fermer */}
        <button type="button" onClick={onClose} className="pdm-close-btn" aria-label="Fermer la fiche produit">
          <X size={19} strokeWidth={2.4} />
        </button>

        {/* Colonne image */}
        <div className="pdm-img-col">
          <img
            src={product.imageUrl}
            alt={product.name}
            className="pdm-img"
            onError={(e) => {
              (e.target as HTMLImageElement).src = FALLBACK_IMG;
            }}
          />
          {product.badge && <span className="pdm-badge">{product.badge}</span>}
          {!product.isAvailable && <span className="pdm-badge out">Indisponible</span>}

          <button
            type="button"
            onClick={handleToggleFav}
            className={`pdm-fav-btn ${isFav ? 'active' : ''}`}
            aria-label={isFav ? 'Retirer des favoris' : 'Ajouter aux favoris'}
          >
            <Heart size={17} fill={isFav ? '#ef4444' : 'none'} color={isFav ? '#ef4444' : '#64748b'} strokeWidth={isFav ? 2.4 : 2} />
          </button>
        </div>

        {/* Colonne informations */}
        <div className="pdm-info-col">
          <h2 className="pdm-title">{product.name}</h2>

          {product.origin && (
            <span className="pdm-origin">
              <MapPin size={13} strokeWidth={2.2} />
              Origine : {product.origin}
            </span>
          )}

          {product.description && <p className="pdm-desc">{product.description}</p>}

          {/* Méta : unité, minimum, disponibilité */}
          <div className="pdm-meta-grid">
            <div className="pdm-meta-item">
              <span className="pdm-meta-label">
                <Tag size={12} /> Unité de vente
              </span>
              <span className="pdm-meta-val">{product.unit}</span>
            </div>
            <div className="pdm-meta-item">
              <span className="pdm-meta-label">
                <Package size={12} /> Commande minimum
              </span>
              <span className="pdm-meta-val">
                {minQty} {product.unit}
                {minQty > 1 ? 's' : ''}
              </span>
            </div>
            <div className="pdm-meta-item">
              <span className="pdm-meta-label">
                {product.isAvailable ? <Check size={12} /> : <AlertCircle size={12} />} Disponibilité
              </span>
              <span className={`pdm-meta-val ${product.isAvailable ? 'ok' : 'ko'}`}>
                {product.isAvailable ? 'En stock' : 'Rupture'}
              </span>
            </div>
          </div>

          {/* Prix */}
          <div className="pdm-price-row">
            <span className="pdm-price">
              {product.price.toFixed(2)} <span className="pdm-price-cur">DH</span>
            </span>
            <span className="pdm-price-unit">par {product.unit}</span>
          </div>

          {/* Quantité + total */}
          <div className="pdm-qty-row">
            <div className="pdm-stepper" aria-label="Quantité">
              <button
                type="button"
                onClick={handleDecrement}
                disabled={qty <= minQty || !product.isAvailable}
                className="pdm-stepper-btn"
                aria-label="Diminuer la quantité"
              >
                <Minus size={15} strokeWidth={2.6} />
              </button>
              <span className="pdm-stepper-qty">{qty}</span>
              <button
                type="button"
                onClick={handleIncrement}
                disabled={!product.isAvailable}
                className="pdm-stepper-btn"
                aria-label="Augmenter la quantité"
              >
                <Plus size={15} strokeWidth={2.6} />
              </button>
            </div>
            <div className="pdm-total">
              <span className="pdm-total-label">Total</span>
              <span className="pdm-total-val">{total.toFixed(2)} DH</span>
            </div>
          </div>

          {initialCartQty > 0 && (
            <p className="pdm-cart-note">
              {initialCartQty} {product.unit}
              {initialCartQty > 1 ? 's' : ''} déjà dans votre panier — l&apos;ajout s&apos;y cumulera.
            </p>
          )}

          {!product.isAvailable && (
            <p className="pdm-unavailable-note">
              Ce produit n&apos;est pas disponible actuellement. Survolez le catalogue ou contactez-nous pour connaître le prochain arrivage.
            </p>
          )}

          {/* CTA */}
          <button
            type="button"
            onClick={handleAdd}
            disabled={!product.isAvailable || added}
            className={`pdm-add-btn ${added ? 'added' : ''}`}
          >
            {added ? (
              <>
                <Check size={18} strokeWidth={2.6} /> Ajouté au panier
              </>
            ) : (
              <>
                <ShoppingCart size={18} strokeWidth={2.2} />
                {product.isAvailable ? `Ajouter ${qty} ${product.unit}${qty > 1 ? 's' : ''} au panier` : 'Produit indisponible'}
              </>
            )}
          </button>
        </div>
      </div>
    </div>
  );
};
