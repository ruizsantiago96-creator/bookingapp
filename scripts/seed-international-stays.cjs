const path = require('node:path');

const project = 'bookingapp-ff02b';
const batchName = 'demo-internacional-v1';

const listings = [
  ['Mérida', 'México', 'Patio de Ceibas', 'boutiqueHotel', 1750],
  ['Mérida', 'México', 'Estudio del Paseo', 'apartment', 1250],
  ['Mérida', 'México', 'Casa de los Naranjos', 'house', 2350],
  ['Cancún', 'México', 'Brisa de Coral', 'beachfront', 2850],
  ['Cancún', 'México', 'Mirador de la Laguna', 'hotel', 2150],
  ['Bogotá', 'Colombia', 'Estancia de los Cerros', 'hotel', 1550],
  ['Bogotá', 'Colombia', 'Estudio Sabana', 'apartment', 1350],
  ['Medellín', 'Colombia', 'Loft de las Flores', 'apartment', 1650],
  ['Medellín', 'Colombia', 'Patio de Orquídeas', 'boutiqueHotel', 1850],
  ['Cartagena', 'Colombia', 'Terraza de las Murallas', 'house', 2450],
  ['Lima', 'Perú', 'Suite Costa Verde', 'apartment', 1600],
  ['Lima', 'Perú', 'Estancia del Barranco', 'boutiqueHotel', 1850],
  ['Lima', 'Perú', 'Mirador del Pacífico', 'hotel', 2200],
  ['Cusco', 'Perú', 'Patio de Piedra', 'boutiqueHotel', 1750],
  ['Cusco', 'Perú', 'Refugio de los Andes', 'cabin', 2100],
  ['Buenos Aires', 'Argentina', 'Loft de los Jacarandás', 'apartment', 1600],
  ['Buenos Aires', 'Argentina', 'Estancia del Mate', 'boutiqueHotel', 2050],
  ['Buenos Aires', 'Argentina', 'Casa de los Pasajes', 'house', 2450],
  ['Bariloche', 'Argentina', 'Refugio de Lengas', 'cabin', 2600],
  ['Bariloche', 'Argentina', 'Ventana del Lago', 'cabin', 2250],
  ['Madrid', 'España', 'Estudio del Prado', 'apartment', 2150],
  ['Madrid', 'España', 'Patio de Lavapiés', 'boutiqueHotel', 2450],
  ['Madrid', 'España', 'Estancia del Retiro', 'hotel', 2900],
  ['Barcelona', 'España', 'Balcón de Gràcia', 'apartment', 2500],
  ['Barcelona', 'España', 'Luz del Mediterráneo', 'beachfront', 3400],
  ['París', 'Francia', 'Estudio de los Tejados', 'apartment', 2850],
  ['París', 'Francia', 'Patio de los Bulevares', 'boutiqueHotel', 3800],
  ['París', 'Francia', 'Estancia del Sena', 'hotel', 3350],
  ['Lyon', 'Francia', 'Rincón de los Pasajes', 'apartment', 2250],
  ['Lyon', 'Francia', 'Casa del Ródano', 'house', 2800],
  ['Roma', 'Italia', 'Patio de Terracota', 'boutiqueHotel', 2800],
  ['Roma', 'Italia', 'Estudio del Tíber', 'apartment', 2400],
  ['Roma', 'Italia', 'Estancia de los Cipreses', 'hotel', 3200],
  ['Florencia', 'Italia', 'Casa del Arno', 'house', 2950],
  ['Florencia', 'Italia', 'Balcón del Olivar', 'apartment', 2300],
  ['Tokio', 'Japón', 'Estudio del Ginkgo', 'apartment', 2350],
  ['Tokio', 'Japón', 'Estancia de las Linternas', 'hotel', 3100],
  ['Tokio', 'Japón', 'Patio de los Cerezos', 'boutiqueHotel', 3500],
  ['Kioto', 'Japón', 'Casa del Jardín de Té', 'house', 2900],
  ['Kioto', 'Japón', 'Refugio del Bambú', 'cabin', 2550],
];

const propertyDetails = {
  apartment: {description: 'Departamento con cocina y zona de trabajo.', amenities: ['wifi', 'kitchen', 'workspace'], photos: [1571460, 1454806, 1571458]},
  beachfront: {description: 'Alojamiento costero con alberca y aire acondicionado.', amenities: ['wifi', 'pool', 'ac'], photos: [261102, 258154, 1134176]},
  boutiqueHotel: {description: 'Habitación de hotel boutique con desayuno incluido.', amenities: ['wifi', 'breakfast', 'ac'], photos: [271624, 271639, 164595]},
  cabin: {description: 'Cabaña con cocina y estacionamiento.', amenities: ['wifi', 'kitchen', 'parking'], photos: [3935333, 803975, 2098405]},
  hotel: {description: 'Habitación de hotel con recepción y aire acondicionado.', amenities: ['wifi', 'front_desk', 'ac'], photos: [271618, 164595, 271624]},
  house: {description: 'Casa entera con cocina y espacio para familias.', amenities: ['wifi', 'kitchen', 'parking'], photos: [106399, 280222, 1396122]},
};

function photoUrl(id) {
  return `https://images.pexels.com/photos/${id}/pexels-photo-${id}.jpeg?auto=compress&cs=tinysrgb&w=800`;
}

function buildListings(owner) {
  return listings.map(([city, country, name, propertyType, nightlyRate], index) => {
    const type = propertyDetails[propertyType];
    const hotel = propertyType === 'hotel' || propertyType === 'boutiqueHotel';
    const family = propertyType === 'house' || propertyType === 'cabin';
    const photoIndex = index % type.photos.length;
    return {
      id: `${batchName}-${String(index + 1).padStart(2, '0')}`,
      data: {
        ownerId: owner.id,
        hostName: owner.name,
        name,
        location: `${city}, ${country}`,
        description: `Anuncio ficticio para probar la app en ${city}, ${country}. ${type.description} Fotografías ilustrativas.`,
        nightlyRate,
        cleaningFee: hotel ? 0 : 180,
        propertyType,
        maxGuests: family ? 4 : 2,
        bedrooms: family ? 2 : 1,
        beds: family ? 3 : 1,
        bathrooms: 1,
        unitsAvailable: hotel ? 3 : 1,
        amenities: type.amenities,
        imageUrls: [photoUrl(type.photos[photoIndex])],
        rating: 0,
        reviewCount: 0,
      },
    };
  });
}

function firestoreValue(value) {
  if (Array.isArray(value)) return {arrayValue: {values: value.map(firestoreValue)}};
  if (Number.isInteger(value)) return {integerValue: String(value)};
  return {stringValue: value};
}

async function verifyPhotos(catalog) {
  const urls = [...new Set(catalog.flatMap(({data}) => data.imageUrls))];
  const results = await Promise.all(urls.map(async (url) => {
    const response = await fetch(url, {method: 'HEAD', signal: AbortSignal.timeout(12000)});
    return response.ok && response.headers.get('content-type')?.startsWith('image/')
      && response.headers.get('access-control-allow-origin') === '*'
      ? null : `${response.status} ${url}`;
  }));
  const failures = results.filter(Boolean);
  if (failures.length) throw new Error(`Unusable listing photos:\n${failures.join('\n')}`);
  console.log(`Verified ${urls.length} listing photos.`);
}

async function applyCatalog(ownerName, checkOnly) {
  const cli = path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib');
  const auth = require(path.join(cli, 'auth'));
  const {requireAuth} = require(path.join(cli, 'requireAuth'));
  const {Client} = require(path.join(cli, 'apiv2'));
  const quiet = {skipLog: {reqBody: true, resBody: true}};
  await requireAuth({...auth.getGlobalDefaultAccount(), nonInteractive: true});
  const firestore = new Client({urlPrefix: 'https://firestore.googleapis.com', apiVersion: 'v1'});
  const identity = new Client({urlPrefix: 'https://identitytoolkit.googleapis.com', apiVersion: 'v1'});
  const database = `projects/${project}/databases/(default)`;
  const existing = new Map();
  let pageToken;
  do {
    const {body} = await firestore.get(`/${database}/documents/hotels`, {
      ...quiet,
      queryParams: {pageSize: 100, 'mask.fieldPaths': 'ownerId', ...(pageToken ? {pageToken} : {})},
    });
    for (const document of body.documents ?? []) {
      existing.set(document.name.split('/').at(-1), document.fields?.ownerId?.stringValue);
    }
    pageToken = body.nextPageToken;
  } while (pageToken);

  const owners = [...new Set(existing.values())].filter(Boolean);
  if (owners.length === 0) throw new Error('No existing hotel owners found.');
  const {body} = await identity.post(`/projects/${project}/accounts:lookup`, {localId: owners}, quiet);
  const matches = (body.users ?? []).filter((user) => user.displayName?.trim() === ownerName);
  if (matches.length !== 1) throw new Error('Owner name did not match exactly one existing hotel owner.');
  const owner = {name: matches[0].displayName, id: matches[0].localId};
  const catalog = buildListings(owner);
  const pending = catalog.filter(({id}) => {
    if (!existing.has(id)) return true;
    if (existing.get(id) !== owner.id) throw new Error(`Listing ID already belongs to another owner: ${id}`);
    return false;
  });
  if (checkOnly || pending.length === 0) {
    console.log(`${catalog.length - pending.length} of ${catalog.length} demo listings are present for ${owner.name}.`);
    return;
  }

  await verifyPhotos(pending);
  const writes = pending.map(({id, data}) => ({
    update: {
      name: `${database}/documents/hotels/${id}`,
      fields: Object.fromEntries(Object.entries(data).map(([key, value]) => [key, firestoreValue(value)])),
    },
    currentDocument: {exists: false},
  }));
  const response = await firestore.post(`/${database}/documents:commit`, {writes}, quiet);
  console.log(`Created ${response.body.writeResults.length} demo listings for ${owner.name}; skipped ${catalog.length - pending.length} existing listings.`);
}

async function main() {
  const args = process.argv.slice(2);
  const apply = args.includes('--apply');
  const check = args.includes('--check');
  if (apply || check) {
    const owner = args.find((arg) => arg.startsWith('--owner-name='))?.slice('--owner-name='.length);
    if (!owner || (apply && check)) throw new Error('Supply --owner-name and either --apply or --check.');
    return applyCatalog(owner, check);
  }
  const catalog = buildListings({id: '', name: ''});
  console.log(`Dry run: ${catalog.length} stays in ${new Set(listings.map(([, country]) => country)).size} countries, priced in MXN.`);
  if (args.includes('--verify-photos')) await verifyPhotos(catalog);
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
