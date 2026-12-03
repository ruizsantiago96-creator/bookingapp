// Script de administración para limpiar la colección "hotels" y poblar 15 alojamientos en Firestore.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const functionsRequire = createRequire(path.resolve('functions/package.json'));
const { initializeApp, cert } = functionsRequire('firebase-admin/app');
const { FieldValue, getFirestore } = functionsRequire('firebase-admin/firestore');

function loadCredential() {
  const rawJson = (process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '').trim();
  if (rawJson.startsWith('{')) {
    const parsed = JSON.parse(rawJson);
    if (typeof parsed.private_key === 'string') {
      parsed.private_key = parsed.private_key.replace(/\\n/g, '\n');
    }
    return cert(parsed);
  }

  const filePath =
    process.argv.slice(2).find((arg) => !arg.startsWith('--')) ||
    process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!filePath) {
    console.error(
      'Uso: node scripts/seed-hotels.mjs <ruta-service-account.json>\n' +
        'o define FIREBASE_SERVICE_ACCOUNT_JSON / GOOGLE_APPLICATION_CREDENTIALS.',
    );
    process.exit(1);
  }
  const parsed = JSON.parse(fs.readFileSync(path.resolve(filePath), 'utf8'));
  return cert(parsed);
}

const PHOTO_POOLS = {
  hotel: [
    'https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1582719508461-905c673771fd?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1542314831-068cd1dbfeeb?auto=format&fit=crop&w=1200&q=80',
  ],
  boutiqueHotel: [
    'https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1578683010236-d716f9a3f461?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1200&q=80',
  ],
  cabin: [
    'https://images.unsplash.com/photo-1510798831971-661eb04b3739?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1449158743715-0a90ebb6d2d8?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1542718610-a1d656d1884c?auto=format&fit=crop&w=1200&q=80',
  ],
  beachfront: [
    'https://images.unsplash.com/photo-1499793983690-e29da59ef1c2?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1520250497591-112f2f40a3f4?auto=format&fit=crop&w=1200&q=80',
  ],
  house: [
    'https://images.unsplash.com/photo-1600596542815-ffad4c1539a9?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1512917774080-9991f1c4c750?auto=format&fit=crop&w=1200&q=80',
  ],
  apartment: [
    'https://images.unsplash.com/photo-1522708323590-d24dbb6b0267?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1502672260266-1c1ef2d93688?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1560448204-e02f11c3d0e2?auto=format&fit=crop&w=1200&q=80',
  ],
};

const CITIES = [
  { city: 'Cancún, México', types: ['beachfront', 'hotel', 'boutiqueHotel'] },
  { city: 'Tulum, México', types: ['boutiqueHotel', 'beachfront', 'house'] },
  { city: 'Playa del Carmen, México', types: ['apartment', 'beachfront', 'hotel'] },
  { city: 'Mérida, México', types: ['house', 'boutiqueHotel', 'hotel'] },
  { city: 'Valle de Bravo, México', types: ['cabin', 'house', 'boutiqueHotel'] },
  { city: 'Oaxaca, México', types: ['boutiqueHotel', 'house', 'apartment'] },
  { city: 'Puebla, México', types: ['hotel', 'boutiqueHotel', 'apartment'] },
  { city: 'Ciudad de México, México', types: ['apartment', 'boutiqueHotel', 'hotel'] },
  { city: 'Guadalajara, México', types: ['apartment', 'hotel', 'boutiqueHotel'] },
  { city: 'Monterrey, México', types: ['hotel', 'apartment', 'house'] },
  { city: 'Los Cabos, México', types: ['beachfront', 'hotel', 'house'] },
  { city: 'Puerto Vallarta, México', types: ['beachfront', 'apartment', 'hotel'] },
  { city: 'San Miguel de Allende, México', types: ['boutiqueHotel', 'house'] },
  { city: 'Guanajuato, México', types: ['boutiqueHotel', 'house'] },
  { city: 'Barcelona, España', types: ['apartment', 'boutiqueHotel'] },
  { city: 'Madrid, España', types: ['apartment', 'hotel'] },
];

const TITLES = {
  hotel: ['Gran Mirador', 'Hotel Horizon', 'Plaza Real', 'Marquesa Suites', 'Palacio Central', 'Casa Imperial', 'Solarium Resort'],
  boutiqueHotel: ['Casa Nube', 'Atelier Nocturno', 'Posada del Arco', 'Villa Serena', 'Jardín Secreto', 'Casa Terracota', 'Patio Dorado'],
  cabin: ['Refugio del Bosque', 'Cabaña Niebla', 'Pino Alto', 'Lago Escondido', 'Mirador Alpino'],
  beachfront: ['Brisa de Coral', 'Arena Blanca', 'Olas del Caribe', 'Costa Turquesa', 'Faro Azul', 'Horizonte Marino'],
  house: ['Residencia Los Arcos', 'Casa Palma', 'Villa Bugambilia', 'Quinta del Sol', 'Casa Piedra', 'Hacienda Blanca'],
  apartment: ['Loft Central', 'Estudio Urbano', 'Terraza Sky', 'Suite Alameda', 'Penthouse Norte', 'Depa Galería', 'Mirador Urbano'],
};

const HOSTS = [
  'Sofía Mendoza',
  'Mateo Navarro',
  'Camila Reyes',
  'Diego Santamaría',
  'Valeria Torres',
  'Sebastián Cruz',
];

function buildPlaces() {
  const places = [];
  for (let i = 0; i < 15; i += 1) {
    const cityEntry = CITIES[i % CITIES.length];
    const propertyType = cityEntry.types[i % cityEntry.types.length];
    const titlePool = TITLES[propertyType];
    const baseTitle = titlePool[i % titlePool.length];
    const cityShort = cityEntry.city.split(',')[0].trim();
    const name = `${baseTitle} ${cityShort}`;
    const photos = PHOTO_POOLS[propertyType];
    const rotatedPhotos = [
      photos[i % photos.length],
      photos[(i + 1) % photos.length],
      photos[(i + 2) % photos.length],
    ];
    const nightlyRate = 1350 + ((i * 270) % 4200);
    const cleaningFee = propertyType === 'hotel' || propertyType === 'boutiqueHotel' ? 0 : 250 + ((i * 50) % 350);
    const maxGuests = propertyType === 'house' || propertyType === 'cabin' ? 4 + (i % 4) : 2 + (i % 3);
    const bedrooms = Math.max(1, Math.ceil(maxGuests / 2));
    const beds = bedrooms + (i % 2);
    const bathrooms = Math.max(1, Math.floor(bedrooms * 0.75) + 1);
    const amenities = ['wifi', 'ac', 'tv'];
    if (propertyType === 'beachfront' || propertyType === 'hotel' || i % 2 === 0) amenities.push('pool');
    if (propertyType === 'house' || propertyType === 'apartment' || propertyType === 'cabin') amenities.push('kitchen');
    if (propertyType === 'hotel' || propertyType === 'boutiqueHotel') amenities.push('breakfast', 'front_desk');
    if (i % 3 === 0) amenities.push('parking');
    if (i % 4 === 0) amenities.push('workspace');

    places.push({
      ownerId: `seed-host-${(i % 6) + 1}`,
      hostName: HOSTS[i % HOSTS.length],
      name,
      location: cityEntry.city,
      description:
        `Alojamiento seleccionado en ${cityEntry.city} con diseño cuidado, excelente ubicación y todo lo necesario para una estancia cómoda.`,
      nightlyRate,
      cleaningFee,
      propertyType,
      maxGuests,
      bedrooms,
      beds,
      bathrooms,
      unitsAvailable: propertyType === 'hotel' || propertyType === 'boutiqueHotel' ? 4 : 1,
      amenities,
      imageUrls: rotatedPhotos,
      rating: Number((4.65 + ((i * 7) % 32) / 100).toFixed(2)),
      reviewCount: 14 + ((i * 11) % 140),
      stripeSandboxEnabled: false,
      createdAt: FieldValue.serverTimestamp(),
    });
  }
  return places;
}

async function main() {
  initializeApp({ credential: loadCredential() });
  const db = getFirestore();
  const hotelsCol = db.collection('hotels');

  const args = process.argv.slice(2);
  const deleteOnly = args.includes('--delete-only');
  const fileArg = args.find((arg) => !arg.startsWith('--'));

  console.log('Eliminando alojamientos actuales...');
  const existing = await hotelsCol.get();
  for (const doc of existing.docs) {
    await db.recursiveDelete(doc.ref);
  }
  console.log(`Eliminados: ${existing.size}`);

  if (deleteOnly) {
    console.log('Listo: se eliminaron todos los alojamientos.');
    return;
  }

  const places = buildPlaces();
  console.log(`Insertando ${places.length} lugares nuevos...`);
  const batch = db.batch();
  for (const place of places) {
    batch.set(hotelsCol.doc(), place);
  }
  await batch.commit();
  console.log('Listo: 15 lugares publicados en Firestore.');
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
