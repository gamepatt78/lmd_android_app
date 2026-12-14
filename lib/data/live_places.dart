// Places where LMD is live (same list as the website lib/livePlaces.js and the back end liveRegion.js).
class LiveGroup {
  const LiveGroup(this.key, this.label, this.title, this.places);
  final String key, label, title;
  final List<(String, String, String)> places;
}

const liveCount = 64;
const liveGroups = [
  LiveGroup('mumbai', 'Near Mumbai', 'Stays near Mumbai', [
    ('Mumbai', 'City', '/hotels/mumbai'),
    ('Navi Mumbai', '17 km from Mumbai', '/hotels/navi-mumbai'),
    ('Thane', '19 km from Mumbai', '/hotels/thane'),
    ('Mira-Bhayandar', '24 km from Mumbai', '/hotels/mira-bhayandar'),
    ('Panvel', '27 km from Mumbai', '/hotels/panvel'),
    ('Mandwa', '30 km from Mumbai', '/hotels/mandwa'),
    ('Kalyan', '33 km from Mumbai', '/hotels/kalyan'),
    ('Kihim', '39 km from Mumbai', '/hotels/kihim'),
    ('Matheran', '42 km from Mumbai', '/hotels/matheran'),
    ('Vasai-Virar', '43 km from Mumbai', '/hotels/vasai-virar'),
    ('Alibaug', '48 km from Mumbai', '/hotels/alibaug'),
    ('Karjat', '50 km from Mumbai', '/hotels/karjat'),
    ('Khopoli', '59 km from Mumbai', '/hotels/khopoli'),
    ('Khandala', '63 km from Mumbai', '/hotels/khandala'),
    ('Lonavala', '66 km from Mumbai', '/hotels/lonavala'),
    ('Kashid', '71 km from Mumbai', '/hotels/kashid'),
    ('Kolad', '81 km from Mumbai', '/hotels/kolad'),
    ('Murud-Janjira', '84 km from Mumbai', '/hotels/murud-janjira'),
    ('Igatpuri', '100 km from Mumbai', '/hotels/igatpuri'),
    ('Dahanu', '101 km from Mumbai', '/hotels/dahanu')
  ]),
  LiveGroup('pune', 'Near Pune', 'Stays near Pune', [
    ('Pune', 'City', '/hotels/pune'),
    ('Pimpri-Chinchwad', '14 km from Pune', '/hotels/pimpri-chinchwad'),
    ('Chakan', '27 km from Pune', '/hotels/chakan'),
    ('Mulshi', '36 km from Pune', '/hotels/mulshi'),
    ('Lavasa', '39 km from Pune', '/hotels/lavasa'),
    ('Pawna Lake', '42 km from Pune', '/hotels/pawna-lake'),
    ('Kamshet', '42 km from Pune', '/hotels/kamshet'),
    ('Tamhini Ghat', '45 km from Pune', '/hotels/tamhini-ghat'),
    ('Lonavala', '54 km from Pune', '/hotels/lonavala'),
    ('Khandala', '57 km from Pune', '/hotels/khandala'),
    ('Rajmachi', '59 km from Pune', '/hotels/rajmachi'),
    ('Wai', '63 km from Pune', '/hotels/wai'),
    ('Panchgani', '66 km from Pune', '/hotels/panchgani'),
    ('Mahabaleshwar', '70 km from Pune', '/hotels/mahabaleshwar'),
    ('Bhimashankar', '70 km from Pune', '/hotels/bhimashankar'),
    ('Shivneri Fort', '75 km from Pune', '/hotels/shivneri-fort'),
    ('Junnar', '76 km from Pune', '/hotels/junnar'),
    ('Baramati', '86 km from Pune', '/hotels/baramati'),
    ('Satara', '95 km from Pune', '/hotels/satara')
  ]),
  LiveGroup('hills', 'Hill stations', 'Hill station stays', [
    ('Lonavala', '54 km from Pune', '/hotels/lonavala'),
    ('Khandala', '57 km from Pune', '/hotels/khandala'),
    ('Matheran', '42 km from Mumbai', '/hotels/matheran'),
    ('Mahabaleshwar', '70 km from Pune', '/hotels/mahabaleshwar'),
    ('Panchgani', '66 km from Pune', '/hotels/panchgani'),
    ('Igatpuri', '100 km from Mumbai', '/hotels/igatpuri'),
    ('Bhandardara', '107 km from Mumbai', '/hotels/bhandardara'),
    ('Malshej Ghat', '92 km from Pune', '/hotels/malshej-ghat'),
    ('Lavasa', '39 km from Pune', '/hotels/lavasa'),
    ('Tamhini Ghat', '45 km from Pune', '/hotels/tamhini-ghat'),
    ('Kamshet', '42 km from Pune', '/hotels/kamshet'),
    ('Panhala', '192 km from Pune', '/hotels/panhala')
  ]),
  LiveGroup('konkan', 'Konkan beaches', 'Beach stays on the Konkan coast', [
    ('Alibaug', '48 km from Mumbai', '/hotels/alibaug'),
    ('Kihim', '39 km from Mumbai', '/hotels/kihim'),
    ('Mandwa', '30 km from Mumbai', '/hotels/mandwa'),
    ('Kashid', '71 km from Mumbai', '/hotels/kashid'),
    ('Murud-Janjira', '84 km from Mumbai', '/hotels/murud-janjira'),
    ('Diveagar', '99 km from Pune', '/hotels/diveagar'),
    ('Shrivardhan', '103 km from Pune', '/hotels/shrivardhan'),
    ('Harihareshwar', '105 km from Pune', '/hotels/harihareshwar'),
    ('Dapoli', '110 km from Pune', '/hotels/dapoli'),
    ('Harnai', '113 km from Pune', '/hotels/harnai'),
    ('Guhagar', '135 km from Pune', '/hotels/guhagar'),
    ('Ganpatipule', '166 km from Pune', '/hotels/ganpatipule'),
    ('Ratnagiri', '180 km from Pune', '/hotels/ratnagiri'),
    ('Tarkarli', '280 km from Pune', '/hotels/tarkarli'),
    ('Malvan', '277 km from Pune', '/hotels/malvan'),
    ('Dahanu', '101 km from Mumbai', '/hotels/dahanu')
  ]),
  LiveGroup(
      'forts', 'Forts & heritage', 'Stays near forts and heritage sites', [
    ('Shivneri Fort', '75 km from Pune', '/hotels/shivneri-fort'),
    ('Junnar', '76 km from Pune', '/hotels/junnar'),
    ('Rajmachi', '59 km from Pune', '/hotels/rajmachi'),
    ('Ellora', '217 km from Pune', '/hotels/ellora'),
    ('Ajanta', '297 km from Pune', '/hotels/ajanta'),
    ('Aurangabad', '217 km from Pune', '/hotels/aurangabad'),
    ('Panhala', '192 km from Pune', '/hotels/panhala'),
    ('Murud-Janjira', '84 km from Mumbai', '/hotels/murud-janjira'),
    ('Lonar', '322 km from Pune', '/hotels/lonar')
  ]),
  LiveGroup('pilgrim', 'Pilgrimage', 'Stays near temples', [
    ('Shirdi', '153 km from Pune', '/hotels/shirdi'),
    ('Trimbakeshwar', '117 km from Mumbai', '/hotels/trimbakeshwar'),
    ('Pandharpur', '181 km from Pune', '/hotels/pandharpur'),
    ('Bhimashankar', '69 km from Mumbai', '/hotels/bhimashankar'),
    ('Nashik', '140 km from Mumbai', '/hotels/nashik'),
    ('Kolhapur', '206 km from Pune', '/hotels/kolhapur')
  ]),
  LiveGroup('lakes', 'Lakes & camping', 'Lakeside stays and camping', [
    ('Pawna Lake', '42 km from Pune', '/hotels/pawna-lake/camping'),
    ('Kamshet', '42 km from Pune', '/hotels/kamshet/camping'),
    ('Mulshi', '36 km from Pune', '/hotels/mulshi/camping'),
    ('Bhandardara', '107 km from Mumbai', '/hotels/bhandardara/camping'),
    ('Kolad', '66 km from Pune', '/hotels/kolad'),
    ('Wai', '63 km from Pune', '/hotels/wai')
  ]),
  LiveGroup('business', 'Business & MIDC', 'Business stays and MIDC areas', [
    ('Mumbai', 'City', '/hotels/mumbai'),
    ('Pune', 'City', '/hotels/pune'),
    ('Navi Mumbai', '17 km from Mumbai', '/hotels/navi-mumbai'),
    ('Thane', '19 km from Mumbai', '/hotels/thane'),
    ('Pimpri-Chinchwad', '14 km from Pune', '/hotels/pimpri-chinchwad'),
    ('Chakan', '27 km from Pune', '/hotels/chakan'),
    ('Ranjangaon', '49 km from Pune', '/hotels/ranjangaon'),
    ('Kurkumbh', '71 km from Pune', '/hotels/kurkumbh'),
    ('Nashik', '140 km from Mumbai', '/hotels/nashik'),
    ('Aurangabad', '217 km from Pune', '/hotels/aurangabad'),
    ('Ahmednagar', '114 km from Pune', '/hotels/ahmednagar'),
    ('Solapur', '237 km from Pune', '/hotels/solapur'),
    ('Sangli', '201 km from Pune', '/hotels/sangli'),
    ('Kolhapur', '206 km from Pune', '/hotels/kolhapur'),
    ('Baramati', '86 km from Pune', '/hotels/baramati'),
    ('Satara', '95 km from Pune', '/hotels/satara')
  ]),
];
