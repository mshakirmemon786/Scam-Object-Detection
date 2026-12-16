/// Descriptions and links for the 29 items of the original gallery feature.
/// They are NOT matched by file name any more. They are meant to be shown only
/// when a custom-trained classifier really recognises the item (Phase 3).
/// [classId] is the planned label of that classifier.
///
/// NOTE: the YouTube links for "banyan_tree", "tando", "itc" and
/// "crop_production" are the same URL in the original app (likely a
/// placeholder) - please review them.

class GalleryItem {
  const GalleryItem({
    required this.classId,
    required this.title,
    required this.description,
    required this.youtubeUrl,
  });

  final String classId;
  final String title;
  final String description;
  final String youtubeUrl;
}

const List<GalleryItem> galleryItems = [
  GalleryItem(
    classId: 'banyan_tree',
    title: 'Banyan Tree',
    description:
        '109 year old tree in Sindh Agrriculture University Tandojam',
    youtubeUrl: 'https://youtu.be/pmT0a1FCh1k',
  ),
  GalleryItem(
    classId: 'christ',
    title: 'Christ the Redeemer',
    description:
        'Christ the Redeemer is an Art Deco statue of Jesus Christ in Rio de Janeiro',
    youtubeUrl: 'https://youtu.be/k_615AauSds',
  ),
  GalleryItem(
    classId: 'wall_of_china',
    title: 'Great Wall of China',
    description:
        'The Great Wall of China is a series of fortifications that were built across the historical northern borders of ancient Chinese states',
    youtubeUrl: 'https://youtu.be/huK1Ye5Dshg',
  ),
  GalleryItem(
    classId: 'vivo',
    title: 'ViVo Y20s',
    description:
        'Android Smart Phone',
    youtubeUrl: 'https://youtu.be/-Rw1hnSMzH4',
  ),
  GalleryItem(
    classId: 'tando',
    title: 'Main Gate of SAU TandoJam',
    description:
        'Main enterance gate of Sindh Agrriculture University Tandojam',
    youtubeUrl: 'https://youtu.be/pmT0a1FCh1k',
  ),
  GalleryItem(
    classId: 'sophia',
    title: 'Sophia',
    description:
        'most advanced human-like robot, Sophia, personifies our dreams for the future of AI',
    youtubeUrl: 'https://youtu.be/dMrX08PxUNY',
  ),
  GalleryItem(
    classId: 'shah_faisal_masjid',
    title: 'Shad Faisal Masque',
    description:
        'The Faisal Mosque is the national mosque of Pakistan, located in capital Islamabad. ',
    youtubeUrl: 'https://youtu.be/sMKdTGY0v7M',
  ),
  GalleryItem(
    classId: 'peacock',
    title: 'PeaCock',
    description:
        'peacock, also called peafowl basic origin and native to the Indian subcontinent',
    youtubeUrl: 'https://youtu.be/ovxJXZdhRdM',
  ),
  GalleryItem(
    classId: 'ranikot',
    title: 'RaniKot Fort',
    description:
        'Ranikot Fort is a historical Talpur fort near Sann, Jamshoro District, Sindh. in Pakistan. Ranikot Fort is also known as The Great Wall of Sindh',
    youtubeUrl: 'https://youtu.be/7PRsCNqPesk',
  ),
  GalleryItem(
    classId: 'everest_mount',
    title: 'Mount Everest',
    description:
        'Mount Everest is Earth\'s highest mountain above sea level',
    youtubeUrl: 'https://youtu.be/fJWFGJr9acE',
  ),
  GalleryItem(
    classId: 'markhor',
    title: 'Markhor',
    description:
        'The Markhor is the national animal of Pakistan',
    youtubeUrl: 'https://youtu.be/Fi6WpFdseaQ',
  ),
  GalleryItem(
    classId: 'minar_e_pakistan',
    title: 'Minar-e-Pakistan',
    description:
        'Minar E Pakistan is a tower located in Lahore, Pakistan. The tower was built between 1960 and 1968 ',
    youtubeUrl: 'https://youtu.be/bGurLQ8GR9c',
  ),
  GalleryItem(
    classId: 'parrot',
    title: 'Parrot',
    description:
        'Parrots are birds of all colors that usually originate from a warm habitat',
    youtubeUrl: 'https://youtu.be/MAygOFn4cRA',
  ),
  GalleryItem(
    classId: 'itc',
    title: 'Department of ITC',
    description:
        'New building of Information technology center Sindh Agrriculture University Tandojam',
    youtubeUrl: 'https://youtu.be/pmT0a1FCh1k',
  ),
  GalleryItem(
    classId: 'deodar_tree',
    title: 'Deodar Tree',
    description:
        'The Himalayan Deodar Cedar (Cedrus doedara), Pakistan\'s national tree',
    youtubeUrl: 'https://youtu.be/onLxN-gAYvA',
  ),
  GalleryItem(
    classId: 'machu_picchu',
    title: 'Machu Picchu',
    description:
        'Machu Picchu is a testament to the power and ingenuity of the Inca empire. Built without the use of mortar, metal tools',
    youtubeUrl: 'https://youtu.be/TikO_dsB3ng',
  ),
  GalleryItem(
    classId: 'mazar_e_quaid',
    title: 'Mazar-e-Quaid',
    description:
        'Mazar-e-Quaid, also known as Jinnah Mausoleum or the National Mausoleum',
    youtubeUrl: 'https://youtu.be/Rh31L83Ws7w',
  ),
  GalleryItem(
    classId: 'opera_house',
    title: 'Sydney Opera House',
    description:
        'The Sydney Opera House is a multi-venue performing arts centre in Sydney. Located on the foreshore of Sydney Harbour',
    youtubeUrl: 'https://youtu.be/QA0WMIryzZs',
  ),
  GalleryItem(
    classId: 'chukar',
    title: 'Chukar',
    description:
        'The chukar (Alectoris chukar) is the official national bird of Pakistan',
    youtubeUrl: 'https://youtu.be/iVqu7kjEsrk',
  ),
  GalleryItem(
    classId: 'colosseum',
    title: 'Colosseum',
    description:
        'The Colosseum is an oval amphitheatre in the centre of the city of Rome',
    youtubeUrl: 'https://youtu.be/eJeF7hDB0UA',
  ),
  GalleryItem(
    classId: 'gize',
    title: 'The Great Pyramid of Giza',
    description:
        'Largest of Egyptian pyramids in a complex also including temples & other Ancient artifacts',
    youtubeUrl: 'https://youtu.be/8VKnGdl4Q3U',
  ),
  GalleryItem(
    classId: 'eiffel',
    title: 'Eiffel Tower',
    description:
        'The Eiffel Tower is a wrought-iron lattice tower on the Champ de Mars in Paris',
    youtubeUrl: 'https://youtu.be/zxmlYAgi49A',
  ),
  GalleryItem(
    classId: 'iphone',
    title: 'Iphone X',
    description:
        'The iPhone X is a smartphone designed, developed and marketed by Apple',
    youtubeUrl: 'https://youtu.be/9gAcxzbuFVA',
  ),
  GalleryItem(
    classId: 'crop_production',
    title: 'Department of Crop Production',
    description:
        'Heart of Sindh Agrriculture University Tandojam department of SAU Tandojam',
    youtubeUrl: 'https://youtu.be/pmT0a1FCh1k',
  ),
  GalleryItem(
    classId: 'kremlin',
    title: 'Kremlin',
    description:
        'Travelers sometimes describe the Kremlin as the Eighth Wonder of the World. The historic fortress complex is the principal symbol of Russia',
    youtubeUrl: 'https://youtu.be/tJa5ZdhDS18',
  ),
  GalleryItem(
    classId: 'eagle',
    title: 'Eagle',
    description:
        'Eagle is the birds of prey of the family Accipitridae',
    youtubeUrl: 'https://youtu.be/Yaq-Qt1TXaw',
  ),
  GalleryItem(
    classId: 'infinix',
    title: 'Infinix Hot 9 play',
    description:
        'Android smart phone',
    youtubeUrl: 'https://youtu.be/fpauXwJ26qQ',
  ),
  GalleryItem(
    classId: 'oppo',
    title: 'Oppo A15s',
    description:
        'Android smart phone',
    youtubeUrl: 'https://youtu.be/jklfSJ6NflY',
  ),
  GalleryItem(
    classId: 'jasmine',
    title: 'Jasmine',
    description:
        'Jasmine was named the national flower of Pakistan',
    youtubeUrl: 'https://youtu.be/S_zYK-qjbq0',
  ),
];
