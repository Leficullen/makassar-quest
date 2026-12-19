import prisma from "@makassar-quest/db";
import { env } from "@makassar-quest/env/server";
import { z } from "zod";
import metadata from "../../../../../docs/catalog/v1/references/catalog-metadata.json";

const catalogMetadata = new Map(metadata.map((item) => [item.uuid, item]));
export const isResearchListing = (id: string) => catalogMetadata.has(id);

export const categoryCode = z.enum([
  "CULINARY", "HERITAGE", "CRAFT", "SOUVENIR", "NATURE", "HIDDEN_GEM", "CULTURE", "MOMENT",
]);

const collectibleFields = { id: true, name: true, collection: true, assetKey: true } as const;

export const visibleExperience = {
  active: true,
  collectible: { isNot: null },
  ...(!env.DEMO_MODE && { isDemo: false }),
} as const;

export async function catalogRows(filters: {
  q?: string;
  category?: string;
  area?: string;
  limit?: number;
} = {}) {
  const { q, category, area, limit } = filters;
  return prisma.experience.findMany({
    where: {
      ...visibleExperience,
      categoryCode: category,
      area: area ? { equals: area, mode: "insensitive" } : undefined,
      OR: q ? [
        { name: { contains: q, mode: "insensitive" } },
        { description: { contains: q, mode: "insensitive" } },
      ] : undefined,
    },
    include: { collectible: { select: collectibleFields } },
    orderBy: [{ category: { sortOrder: "asc" } }, { name: "asc" }, { id: "asc" }],
    take: limit,
  });
}

export async function catalogDetail(id: string, db: Pick<typeof prisma, "experience"> = prisma) {
  return db.experience.findFirst({
    where: { id, ...visibleExperience },
    include: { collectible: { select: collectibleFields } },
  });
}

type CatalogRow = Awaited<ReturnType<typeof catalogRows>>[number];

export function experienceView(row: CatalogRow) {
  const {
    id, name, categoryCode, description, area, latitude, longitude, durationMinutes,
    priceMinIdr, priceMaxIdr, imageAsset, collectible, isDemo,
  } = row;
  if (!collectible) throw new Error("Catalog experience is missing its collectible");
  return {
    id, name, category: categoryCode, description, area,
    location: latitude === null || longitude === null ? null : { latitude, longitude },
    durationMinutes, priceMinIdr, priceMaxIdr, imageAsset, collectible, isDemo,
    provenance: catalogMetadata.has(id) ? {
      entityType: catalogMetadata.get(id)!.entityType,
      coordinatePrecision: catalogMetadata.get(id)!.coordinatePrecision,
      priceEstimated: Boolean(catalogMetadata.get(id)!.priceSourceUrl),
      needsFieldVerification: true,
    } : null,
  };
}
