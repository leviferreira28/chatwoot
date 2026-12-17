import wootAPI from './apiClient';

// Plans on the public pricing page and in the sign-up (Super Admin › Planos)
export const getPublicPlans = async () => {
  const response = await wootAPI.get('api/v1/kz_plans');
  return response.data;
};
