// Demo restaurant data (spec §17). Invented suppliers and prices, AUD ex GST.
// Used by the emulator seed now, and later for the App Review demo restaurant.

export const RESTAURANT_ID = 'demo';

export const restaurant = {
  name: 'LASEN (Demo)',
  isDemo: true,
  timeZone: 'Australia/Melbourne',
  tradingDayStartMinutes: 240,
  priceAlertPct: 5,
};

// Demo logins. Password for all: DEMO_PASSWORD.
export const DEMO_PASSWORD = 'lasen-demo-2026';
export const people = [
  { key: 'mai', name: 'Mai Nguyen', email: 'mai@demo.lasen.au', role: 'owner', status: 'active' },
  { key: 'linh', name: 'Linh', email: 'linh@demo.lasen.au', role: 'staff', status: 'active' },
  { key: 'minh', name: 'Minh', email: 'minh@demo.lasen.au', role: 'staff', status: 'active' },
  { key: 'thao', name: 'Thảo', email: 'thao@demo.lasen.au', role: 'staff', status: 'active' },
  { key: 'khoa', name: 'Khoa', email: 'khoa@demo.lasen.au', role: 'staff', status: 'invited' },
  { key: 'hung', name: 'Hùng', email: 'hung@demo.lasen.au', role: 'staff', status: 'removed' },
];

const ALL_DAYS = [1, 2, 3, 4, 5, 6, 7]; // 1 = Monday … 7 = Sunday

export const suppliers = [
  { id: 'sup_freshveg', name: 'Fresh Veg Co', contact: '+61 400 000 001', orderChannel: 'sms', cutoffMinutes: 960, cutoffDays: ALL_DAYS, sortOrder: 0 },
  { id: 'sup_southside', name: 'Southside Meats', contact: '+61 400 000 002', orderChannel: 'whatsapp', cutoffMinutes: 840, cutoffDays: [1, 2, 3, 4, 5, 6], sortOrder: 1 },
  { id: 'sup_harbour', name: 'Harbour Drinks', contact: 'orders@harbourdrinks.example', orderChannel: 'email', cutoffMinutes: 960, cutoffDays: [1, 4], sortOrder: 2 },
  { id: 'sup_saigon', name: 'Saigon Pantry', contact: '+61 400 000 004', orderChannel: 'phone', cutoffMinutes: 960, cutoffDays: ALL_DAYS, sortOrder: 3 },
];

export const categories = [
  { id: 'cat_meat', section: 'boh', name: 'Meat', sortOrder: 0 },
  { id: 'cat_veg', section: 'boh', name: 'Veggies', sortOrder: 1 },
  { id: 'cat_sauce', section: 'boh', name: 'Sauce', sortOrder: 2 },
  { id: 'cat_dry', section: 'boh', name: 'Dry Ingredients', sortOrder: 3 },
  { id: 'cat_frozen', section: 'boh', name: 'Frozen Ingredients', sortOrder: 4 },
  { id: 'cat_soup', section: 'boh', name: 'Soup base', sortOrder: 5 },
  { id: 'cat_soft', section: 'foh', name: 'Soft Drink', sortOrder: 0 },
  { id: 'cat_milk', section: 'foh', name: 'Milk & Cream', sortOrder: 1 },
  { id: 'cat_syrup', section: 'foh', name: 'Syrup', sortOrder: 2 },
  { id: 'cat_powder', section: 'foh', name: 'Powder Ingredients', sortOrder: 3 },
  { id: 'cat_pack', section: 'foh', name: 'Packaging', sortOrder: 4, isPackaging: true },
];

// [id, name, unit, par, categoryId, supplierId, extras]
const I = (id, name, unit, par, categoryId, supplierId, extra = {}) => ({
  id, name, unit, par, categoryId, supplierId,
  countStock: extra.countStock ?? true,
  alsoCalled: extra.alsoCalled ?? [],
  packs: extra.packs ?? [],
  price: extra.price,
});

const boh = [
  I('i_brisket', 'Beef Brisket', 'kg', 6, 'cat_meat', 'sup_southside', { countStock: false, price: 14.2 }),
  I('i_chicken', 'Chicken Marryland', 'kg', 8, 'cat_meat', 'sup_southside', { countStock: false, price: 6.9 }),
  I('i_crispypork', 'Crispy Pork', 'kg', 3, 'cat_meat', 'sup_southside', { price: 18.5 }),
  I('i_beefbones', 'Beef bones', 'kg', 10, 'cat_meat', 'sup_southside', { price: 3.2 }),
  I('i_chilli', 'Long red chilli', 'kg', 1, 'cat_veg', 'sup_freshveg', { alsoCalled: ['ớt'], packs: [{ name: 'box', size: 5 }], price: 8.2 }),
  I('i_onion', 'Onion', 'kg', 4, 'cat_veg', 'sup_freshveg', { alsoCalled: ['hành'], packs: [{ name: 'bag', size: 10 }], price: 1.4 }),
  I('i_cucumber', 'Cucumber', 'kg', 3, 'cat_veg', 'sup_freshveg', { countStock: false, price: 3.5 }),
  I('i_ginger', 'Ginger', 'kg', 1, 'cat_veg', 'sup_freshveg', { alsoCalled: ['gừng'], price: 9.0 }),
  I('i_garlic', 'Garlic', 'kg', 1, 'cat_veg', 'sup_freshveg', { alsoCalled: ['tỏi'], price: 7.5 }),
  I('i_shallot', 'Shallot', 'kg', 1, 'cat_veg', 'sup_freshveg', { price: 6.0 }),
  I('i_lemongrass', 'Lemongrass', 'kg', 1, 'cat_veg', 'sup_freshveg', { alsoCalled: ['sả'], price: 8.0 }),
  I('i_chillipaste', 'Chilli paste', 'kg', 3, 'cat_sauce', null),
  I('i_hoisin', 'Hoisin Peanut sauce', 'kg', 2, 'cat_sauce', null),
  I('i_annatto', 'Annatto oil', 'L', 1, 'cat_sauce', 'sup_saigon', { price: 12.0 }),
  I('i_fishsauce', 'Fish sauce', 'L', 3, 'cat_sauce', 'sup_saigon', { alsoCalled: ['nước mắm'], price: 5.5 }),
  I('i_bbhpaste', 'BBH Master Paste', 'kg', 1, 'cat_sauce', null),
  I('i_shallots_fried', 'Fried Shallots', 'kg', 1, 'cat_dry', 'sup_saigon', { alsoCalled: ['hành phi'], price: 16.0 }),
  I('i_peanut', 'Crushed Peanut', 'kg', 1, 'cat_dry', 'sup_saigon', { alsoCalled: ['đậu phộng'], price: 9.5 }),
  I('i_staranise', 'Star anise', 'kg', 0.2, 'cat_dry', 'sup_saigon', { alsoCalled: ['hoa hồi'], price: 32.0 }),
  I('i_cinnamon', 'Cinnamon', 'kg', 0.2, 'cat_dry', 'sup_saigon', { price: 28.0 }),
  I('i_rocksugar', 'Rock sugar', 'kg', 1, 'cat_dry', 'sup_saigon', { price: 6.5 }),
  I('i_sugar', 'Sugar', 'kg', 2, 'cat_dry', 'sup_saigon', { price: 1.8 }),
  I('i_salt', 'Salt', 'kg', 1, 'cat_dry', 'sup_saigon', { price: 1.2 }),
  I('i_vegoil', 'Vegetable oil', 'L', 5, 'cat_dry', 'sup_saigon', { price: 3.1 }),
  I('i_rice', 'Jasmine rice', 'kg', 10, 'cat_dry', 'sup_saigon', { packs: [{ name: 'bag', size: 25 }], price: 2.2 }),
  I('i_chips', 'Chips', 'kg', 10, 'cat_frozen', 'sup_saigon', { packs: [{ name: 'carton', size: 10 }], price: 4.2 }),
  I('i_dough', 'Frozen Dough', 'pcs', 40, 'cat_frozen', 'sup_saigon', { price: 0.6 }),
  I('i_pate', 'Frozen Pate', 'kg', 2, 'cat_frozen', 'sup_saigon', { price: 15.0 }),
  I('i_beefstock', 'Beef stock', 'portion', 60, 'cat_soup', null),
  I('i_chickenstock', 'Chicken Pho stock', 'portion', 60, 'cat_soup', null),
  I('i_cookedrice', 'Cooked Rice', 'kg', 6, 'cat_soup', null),
].map(x => ({ ...x, section: 'boh' }));

const foh = [
  I('i_pepsi', 'Pepsi', 'can', 10, 'cat_soft', 'sup_harbour', { packs: [{ name: 'tray', size: 24 }], price: 0.95 }),
  I('i_pepsimax', 'Pepsi Max', 'can', 10, 'cat_soft', 'sup_harbour', { packs: [{ name: 'tray', size: 24 }], price: 0.95 }),
  I('i_lemonade', 'Lemonade', 'can', 5, 'cat_soft', 'sup_harbour', { price: 0.9 }),
  I('i_coconut', 'Coconut Water', 'bottle', 2, 'cat_soft', 'sup_harbour', { price: 2.4 }),
  I('i_condensed', 'Condensed Milk', 'can', 2, 'cat_milk', 'sup_saigon', { price: 2.1 }),
  I('i_milk', 'Full-cream Milk', 'bottle', 1, 'cat_milk', 'sup_freshveg', { price: 3.3 }),
  I('i_oatmilk', 'Milklab Oatmilk', 'bottle', 2, 'cat_milk', 'sup_harbour', { packs: [{ name: 'case', size: 6 }], price: 3.9 }),
  I('i_coffee', 'Coffee ground', 'kg', 2, 'cat_powder', 'sup_saigon', { alsoCalled: ['cà phê'], price: 32.0 }),
  I('i_matcha', 'Matcha powder', 'kg', 2, 'cat_powder', 'sup_saigon', { price: 85.0 }),
  I('i_calamansi', 'Calamansi syrup', 'bottle', 1, 'cat_syrup', 'sup_saigon', { price: 11.0 }),
  I('i_napkins', 'Napkins', 'pack', 2, 'cat_pack', 'sup_saigon', { price: 4.5 }),
  I('i_burgerbox', 'Burger Box', 'sleeve', 1, 'cat_pack', 'sup_saigon', { price: 12.0 }),
  I('i_clingwrap', 'Cling wrap', 'roll', 0.5, 'cat_pack', 'sup_saigon', { price: 18.0 }),
  I('i_blackcoffee', 'Black coffee', 'portion', 20, 'cat_powder', null),
  I('i_coffeebase', 'Coffee Base', 'L', 1, 'cat_powder', null),
].map(x => ({ ...x, section: 'foh' }));

export const items = [...boh, ...foh];

export const recipes = [
  {
    id: 'rc_beefpho', section: 'boh', name: 'Beef Pho stock', yieldItemId: 'i_beefstock', yieldQty: 49, sortOrder: 0,
    notes: 'Simmer bones 8 hours. Skim often.',
    ingredients: [
      ['i_beefbones', 10], ['i_brisket', 3], ['i_onion', 2], ['i_ginger', 0.4], ['i_staranise', 0.03],
      ['i_cinnamon', 0.02], ['i_rocksugar', 0.2], ['i_fishsauce', 0.3], ['i_salt', 0.1],
    ],
  },
  {
    id: 'rc_chickenpho', section: 'boh', name: 'Chicken Pho stock', yieldItemId: 'i_chickenstock', yieldQty: 49, sortOrder: 1,
    ingredients: [
      ['i_chicken', 8], ['i_onion', 2], ['i_ginger', 0.5], ['i_staranise', 0.02], ['i_cinnamon', 0.01],
      ['i_rocksugar', 0.15], ['i_fishsauce', 0.25], ['i_salt', 0.1], ['i_shallot', 0.3], ['i_garlic', 0.1], ['i_sugar', 0.05],
    ],
  },
  {
    id: 'rc_chillipaste', section: 'boh', name: 'Chilli Paste', yieldItemId: 'i_chillipaste', yieldQty: 5, sortOrder: 2,
    ingredients: [
      ['i_chilli', 2], ['i_garlic', 0.5], ['i_shallot', 0.5], ['i_annatto', 0.3], ['i_lemongrass', 0.4],
      ['i_sugar', 0.3], ['i_fishsauce', 0.2], ['i_salt', 0.05], ['i_vegoil', 1],
    ],
  },
  {
    id: 'rc_bbh', section: 'boh', name: 'BBH Master Paste', yieldItemId: 'i_bbhpaste', yieldQty: 2, sortOrder: 3,
    ingredients: [
      ['i_chillipaste', 0.5], ['i_lemongrass', 0.4], ['i_shallot', 0.3], ['i_garlic', 0.2], ['i_annatto', 0.1],
      ['i_fishsauce', 0.15], ['i_sugar', 0.1], ['i_salt', 0.03], ['i_vegoil', 0.2], ['i_ginger', 0.05],
      ['i_onion', 0.2], ['i_rocksugar', 0.05],
    ],
  },
  {
    id: 'rc_rice', section: 'boh', name: 'Cooked Rice', yieldItemId: 'i_cookedrice', yieldQty: 6, yieldIsEstimate: true, sortOrder: 4,
    ingredients: [['i_rice', 2.5]],
  },
  {
    id: 'rc_coffeebase', section: 'foh', name: 'Coffee Base', yieldItemId: 'i_coffeebase', yieldQty: 1, sortOrder: 0,
    ingredients: [['i_coffee', 0.15], ['i_condensed', 1]],
  },
  {
    id: 'rc_blackcoffee', section: 'foh', name: 'Black coffee', yieldItemId: 'i_blackcoffee', yieldQty: 10, sortOrder: 1,
    ingredients: [['i_coffee', 0.2]],
  },
].map(r => ({ ...r, ingredients: r.ingredients.map(([itemId, qty]) => ({ itemId, qty })) }));
