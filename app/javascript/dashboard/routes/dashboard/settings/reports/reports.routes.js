import { INSTALLATION_TYPES } from 'dashboard/constants/installationTypes';
import { FEATURE_FLAGS } from 'dashboard/featureFlags';
import { frontendURL } from '../../../../helper/URLHelper';

import ReportsWrapper from './components/ReportsWrapper.vue';
import Index from './Index.vue';

import AgentReportsIndex from './AgentReportsIndex.vue';
import InboxReportsIndex from './InboxReportsIndex.vue';
import LabelReportsIndex from './LabelReportsIndex.vue';
import TeamReportsIndex from './TeamReportsIndex.vue';

import AgentReportsShow from './AgentReportsShow.vue';
import InboxReportsShow from './InboxReportsShow.vue';
import LabelReportsShow from './LabelReportsShow.vue';
import TeamReportsShow from './TeamReportsShow.vue';

import AgentReports from './AgentReports.vue';
import InboxReports from './InboxReports.vue';
import LabelReports from './LabelReports.vue';
import TeamReports from './TeamReports.vue';

import BotReports from './BotReports.vue';
import CsatResponses from './CsatResponses.vue';
import LiveReports from './LiveReports.vue';
import MonitorShow from './monitors/MonitorShow.vue';
import MonitorsIndex from './monitors/MonitorsIndex.vue';
import SLAReports from './SLAReports.vue';
import PauseReports from './PauseReports.vue';
import ReturnReports from './ReturnReports.vue';
import MetaReports from './MetaReports.vue';
import CallReports from './CallReports.vue';
import QualityAuditReports from './QualityAuditReports.vue';

const meta = {
  featureFlag: FEATURE_FLAGS.REPORTS,
  permissions: ['administrator', 'report_manage'],
};

// "Grupos de permissão": a group with "Ver relatórios" sees the reports it lists
const reportMeta = key => ({
  ...meta,
  permissions: ['administrator', 'report_manage', `kz_report_${key}`],
});
// Reports of KzChat's own, for administrators and the groups that list them
const kzReportMeta = key => ({
  ...meta,
  permissions: ['administrator', `kz_report_${key}`],
});

const monitorsMeta = {
  ...meta,
  featureFlag: FEATURE_FLAGS.CONVERSATION_MONITORS,
  installationTypes: [INSTALLATION_TYPES.ENTERPRISE, INSTALLATION_TYPES.CLOUD],
};

const oldReportRoutes = [
  {
    path: 'agent',
    name: 'agent_reports',
    meta: reportMeta('agents'),
    component: AgentReports,
  },
  {
    path: 'inboxes',
    name: 'inbox_reports',
    meta: reportMeta('inboxes'),
    component: InboxReports,
  },
  {
    path: 'label',
    name: 'label_reports',
    meta: reportMeta('labels'),
    component: LabelReports,
  },
  {
    path: 'teams',
    name: 'team_reports',
    meta: reportMeta('teams'),
    component: TeamReports,
  },
];

const revisedReportRoutes = [
  {
    path: 'agents_overview',
    name: 'agent_reports_index',
    meta: reportMeta('agents'),
    component: AgentReportsIndex,
  },
  {
    path: 'agents/:id',
    name: 'agent_reports_show',
    meta: reportMeta('agents'),
    component: AgentReportsShow,
  },

  {
    path: 'inboxes_overview',
    name: 'inbox_reports_index',
    meta: reportMeta('inboxes'),
    component: InboxReportsIndex,
  },
  {
    path: 'inboxes/:id',
    name: 'inbox_reports_show',
    meta: reportMeta('inboxes'),
    component: InboxReportsShow,
  },
  {
    path: 'teams_overview',
    name: 'team_reports_index',
    meta: reportMeta('teams'),
    component: TeamReportsIndex,
  },
  {
    path: 'teams/:id',
    name: 'team_reports_show',
    meta: reportMeta('teams'),
    component: TeamReportsShow,
  },
  {
    path: 'labels_overview',
    name: 'label_reports_index',
    meta: reportMeta('labels'),
    component: LabelReportsIndex,
  },
  {
    path: 'labels/:id',
    name: 'label_reports_show',
    meta: reportMeta('labels'),
    component: LabelReportsShow,
  },
];

export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/reports/monitors'),
      name: 'monitor_reports_index',
      meta: monitorsMeta,
      component: MonitorsIndex,
    },
    {
      path: frontendURL('accounts/:accountId/reports'),
      component: ReportsWrapper,
      children: [
        {
          path: 'monitors/:monitorId',
          name: 'monitor_reports_show',
          meta: monitorsMeta,
          component: MonitorShow,
        },
        {
          path: '',
          redirect: to => {
            return { name: 'account_overview_reports', params: to.params };
          },
        },
        {
          path: 'overview',
          name: 'account_overview_reports',
          meta: reportMeta('overview'),
          component: LiveReports,
        },
        {
          path: 'conversation',
          name: 'conversation_reports',
          meta: reportMeta('conversations'),
          component: Index,
        },
        ...oldReportRoutes,
        ...revisedReportRoutes,
        {
          path: 'sla',
          name: 'sla_reports',
          meta: reportMeta('sla'),
          component: SLAReports,
        },
        {
          path: 'csat',
          name: 'csat_reports',
          meta: reportMeta('csat'),
          component: CsatResponses,
        },
        {
          path: 'bot',
          name: 'bot_reports',
          meta: reportMeta('bot'),
          component: BotReports,
        },
        {
          path: 'pauses',
          name: 'pause_reports',
          meta: kzReportMeta('pauses'),
          component: PauseReports,
        },
        {
          path: 'returns',
          name: 'return_reports',
          meta: kzReportMeta('returns'),
          component: ReturnReports,
        },
        {
          path: 'calls',
          name: 'call_reports',
          meta: kzReportMeta('calls'),
          component: CallReports,
        },
        {
          path: 'meta',
          name: 'meta_reports',
          meta: kzReportMeta('meta'),
          component: MetaReports,
        },
        {
          path: 'audit',
          name: 'quality_audit_reports',
          meta: {
            ...kzReportMeta('audit'),
            featureFlag: FEATURE_FLAGS.QUALITY_AUDIT,
          },
          component: QualityAuditReports,
        },
      ],
    },
  ],
};
