import { adFreeWindowEnd, adReferral } from '../adReferral';

describe('adReferral', () => {
  it('reads the ad and its free template window', () => {
    const ad = { at: 1700000000, headline: 'Plano 600 mega' };
    expect(adReferral({ additional_attributes: { ad_referral: ad } })).toEqual(
      ad
    );
    expect(adReferral({ additional_attributes: {} })).toBeNull();
    expect(adFreeWindowEnd(ad).getTime()).toBe((1700000000 + 72 * 3600) * 1000);
  });
});
