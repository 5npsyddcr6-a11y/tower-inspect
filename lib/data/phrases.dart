/// Starter library of deficiency wording, taken from the 2026 sample reports.
/// Key = checklist item id. Each entry is (description, recommendation, typical priority).
/// Phrases the inspectors type are added to the user library at run time.
const starterPhrases = <String, List<(String, String, String)>>{
  '1.1': [('Vegetation has grown over the access route / power line route.', 'Remove vegetation and maintain perimeter clearance.', 'C')],
  '2.2': [
    ('Materials left in the shelter.', 'Remove materials and dispose accordingly.', 'C'),
    ('Garbage was left behind.', 'The waste is deposited and a new bag is put in place.', 'R'),
  ],
  '3.2': [
    ('Generator panel shows signs of corrosion.', 'Repair or replace corroded components.', 'C'),
    ('DC box is not properly sealed.', 'Add screws to prevent water ingress.', 'C'),
  ],
  '4.1': [('Unused / cut transmission lines still in place.', 'Remove all unused or cut transmission lines if no future use is planned.', 'C')],
  '4.2': [
    ('The hangers for the DC line are missing.', 'Install supports to secure DC lines.', 'C'),
    ('TX line supports at multiple locations are loose.', 'Tighten supports to secure transmission lines.', 'C'),
  ],
  '4.8': [('Slack coil is not secured with metal clips.', 'Secure coil using two metal clips; remove zip ties if present.', 'C')],
  '5.6': [
    ('Required warning sign at entry fence is missing.', 'Install warning sign.', 'R'),
    ('The warning sign on the roof access door is not installed.', 'Reinstall signs according to standards.', 'C'),
  ],
  '7.3': [('Anode lead at anchor is not properly connected to anchor shaft.', 'Reconnect anode lead and verify continuity.', 'C')],
  '8.2': [
    ('Cable entry port is not sealed.', 'Seal entry port to prevent water penetration.', 'C'),
    ('PVC conduit in shelter shows gaps.', 'Repair or replace conduit seal.', 'C'),
  ],
  '8.8': [
    ('Emergency lighting is not operational.', 'Replace battery or fixture and test system.', 'C'),
    ('Outside shelter lighting is not functional.', 'Repair or replace lighting fixture.', 'C'),
  ],
  '8.10': [('Shelter floor tiles show damage.', 'Repair damaged floor section and restore safe surface.', 'C')],
  '8.12': [('Several cable clamps show signs of rust.', 'Clean, repair or replace corroded components.', 'C')],
  '8.13': [
    ('Fire extinguisher past inspection date.', 'Inspect or replace the fire extinguisher.', 'C'),
    ('Eye wash bottle expired.', 'Replace outdated eye wash bottle.', 'C'),
    ('First aid kit is missing its tag.', 'Inspect / replace expired or missing components.', 'C'),
  ],
  '9.1': [('Tower verticality does not meet CSA S37-24 tolerances.', 'We consider the condition acceptable; however, we recommend monitoring it during the next inspection.', 'D')],
  '9.3': [('Guy tension does not meet CSA S37-24 requirements.', 'Adjust guy tension to meet CSA S37-24.', 'C')],
  '9.6': [
    ('Double nut is loose.', 'Tighten bolt accordingly.', 'C'),
    ('Pinwheel bolts are not torqued properly.', 'Tighten bolts accordingly.', 'C'),
  ],
  '9.10': [('One DC clip is missing.', 'Reinstall or tighten support.', 'C')],
  '9.16': [('Galvanization of a brace is poorly applied.', 'Remove corrosion and apply protective coating.', 'C')],
  '10.2': [
    ('Cut grounding cables at busbar still in place.', 'Remove cut grounding cables.', 'C'),
    ('Broken ground connection to busbar.', 'Tighten or replace attachment and verify continuity.', 'C'),
  ],
  '10.4': [('Heat shrinks on grounding connections are cracked or missing.', 'Re-tape or replace heat shrink to ensure proper sealing.', 'C')],
  '11.3': [('Antenna hardware shows corrosion.', 'Remove corrosion and apply protective coating.', 'C')],
  '13.6': [('Guy grips show signs of slippage.', 'Reinstall or replace guy grips and verify tension.', 'B')],
  '13.11': [('The cap at the top of fall arrest shows deterioration.', 'Replaced.', 'R')],
};
