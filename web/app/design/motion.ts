/**
 * Mouvement : durées, courbes, réglages GSAP par défaut.
 * Valeurs de départ à ajuster au ressenti. Tout passe par ces tokens.
 */

export const duration = {
  micro: 0.18,
  enter: 0.7,
  page: 0.8,
  scene: 1.2,
} as const;

export const ease = {
  out: "power3.out",
  inOut: "power3.inOut",
  expo: "expo.out",
} as const;

export const stagger = 0.06;

/** Vrai si l'utilisateur demande de réduire les animations. */
export function prefersReducedMotion(): boolean {
  return typeof window !== "undefined" && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
}

/** Vrai si l'appareil est probablement trop faible pour une scène 3D complète. */
export function isLowPowerDevice(): boolean {
  if (typeof navigator === "undefined") return false;
  const nav = navigator as Navigator & {
    deviceMemory?: number;
    connection?: { saveData?: boolean };
  };
  return (
    nav.connection?.saveData === true ||
    (nav.deviceMemory !== undefined && nav.deviceMemory <= 4) ||
    (nav.hardwareConcurrency !== undefined && nav.hardwareConcurrency <= 4)
  );
}

/**
 * Révélation en cascade (fondu + glissement) avec GSAP.
 * Usage : `reveal(gsap, document.querySelectorAll('[data-reveal]'))`.
 * Respecte prefers-reduced-motion. Au plus 8 éléments décalés.
 */
export function reveal(
  gsap: typeof import("gsap").gsap,
  targets: string | Element | Element[] | NodeListOf<Element>,
  opts: { y?: number; delay?: number } = {},
): void {
  if (prefersReducedMotion()) {
    gsap.set(targets, { opacity: 1, y: 0 });
    return;
  }
  gsap.fromTo(
    targets,
    { opacity: 0, y: opts.y ?? 24 },
    {
      opacity: 1,
      y: 0,
      duration: duration.enter,
      ease: ease.out,
      delay: opts.delay ?? 0,
      stagger: { each: stagger, amount: stagger * 8 },
      clearProps: "transform",
    },
  );
}
