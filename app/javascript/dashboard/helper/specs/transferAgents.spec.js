import { availabilityOf, sortAgentsForTransfer } from '../transferAgents';

describe('sortAgentsForTransfer', () => {
  it('puts available agents first, then busy, then offline, by name', () => {
    const agents = [
      { id: 1, name: 'Carla', availability_status: 'offline' },
      { id: 2, name: 'Bruno', availability_status: 'online' },
      { id: 3, name: 'Ana', availability_status: 'busy' },
      { id: 4, name: 'Alice', availability_status: 'online' },
    ];

    expect(sortAgentsForTransfer(agents).map(agent => agent.id)).toEqual([
      4, 2, 3, 1,
    ]);
  });

  it('treats an unknown status as offline', () => {
    expect(availabilityOf({ availability_status: undefined })).toBe('offline');
  });
});
