package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// KubeSystemUpdateSpec defines the desired state of KubeSystemUpdate
type KubeSystemUpdateSpec struct {
	// TargetComponents specifies which kube-system components to update
	// +kubebuilder:validation:Required
	TargetComponents []KubeSystemComponent `json:"targetComponents"`

	// UpdateStrategy defines how to perform the update
	// +kubebuilder:default="RollingUpdate"
	// +kubebuilder:validation:Enum=RollingUpdate;Recreate;BlueGreen;Canary
	UpdateStrategy string `json:"updateStrategy,omitempty"`

	// MaxUnavailable specifies the maximum number of nodes that can be unavailable during update
	// +kubebuilder:default="25%"
	MaxUnavailable string `json:"maxUnavailable,omitempty"`

	// MaxSurge specifies the maximum number of nodes that can be created above the desired number
	// +kubebuilder:default="25%"
	MaxSurge string `json:"maxSurge,omitempty"`

	// RollbackEnabled enables automatic rollback on failure
	// +kubebuilder:default=true
	RollbackEnabled bool `json:"rollbackEnabled,omitempty"`

	// RollbackTimeout specifies the timeout for rollback operations
	// +kubebuilder:default="15m"
	RollbackTimeout string `json:"rollbackTimeout,omitempty"`

	// PreUpdateChecks specifies checks to run before updating
	PreUpdateChecks []UpdateCheck `json:"preUpdateChecks,omitempty"`

	// PostUpdateChecks specifies checks to run after updating
	PostUpdateChecks []UpdateCheck `json:"postUpdateChecks,omitempty"`

	// MaintenanceWindow specifies when updates can be performed
	MaintenanceWindow *MaintenanceWindow `json:"maintenanceWindow,omitempty"`

	// NotificationConfig specifies how to send notifications
	NotificationConfig *NotificationConfig `json:"notificationConfig,omitempty"`

	// AuditEnabled enables comprehensive auditing
	// +kubebuilder:default=true
	AuditEnabled bool `json:"auditEnabled,omitempty"`

	// SecurityScanEnabled enables security scanning before updates
	// +kubebuilder:default=true
	SecurityScanEnabled bool `json:"securityScanEnabled,omitempty"`
}

// KubeSystemComponent represents a kube-system component to update
type KubeSystemComponent struct {
	// Name is the name of the component
	// +kubebuilder:validation:Required
	Name string `json:"name"`

	// Type is the type of component
	// +kubebuilder:validation:Required
	// +kubebuilder:validation:Enum=Deployment;DaemonSet;StatefulSet;Pod;Service;ConfigMap;Secret;RBAC;CRD;Operator
	Type string `json:"type"`

	// Namespace is the namespace of the component
	// +kubebuilder:default="kube-system"
	Namespace string `json:"namespace,omitempty"`

	// TargetVersion specifies the target version to update to
	TargetVersion string `json:"targetVersion,omitempty"`

	// UpdatePriority specifies the priority for updates (1-10, 10 being highest)
	// +kubebuilder:default=5
	// +kubebuilder:validation:Minimum=1
	// +kubebuilder:validation:Maximum=10
	UpdatePriority int `json:"updatePriority,omitempty"`

	// Dependencies lists components that must be updated before this one
	Dependencies []string `json:"dependencies,omitempty"`

	// HealthCheck specifies how to check if the component is healthy
	HealthCheck *HealthCheck `json:"healthCheck,omitempty"`

	// RollbackStrategy specifies how to rollback this component
	RollbackStrategy string `json:"rollbackStrategy,omitempty"`

	// Critical indicates if this is a critical component
	Critical bool `json:"critical,omitempty"`
}

// UpdateCheck represents a check to perform during updates
type UpdateCheck struct {
	// Name is the name of the check
	Name string `json:"name"`

	// Type is the type of check
	// +kubebuilder:validation:Enum=Command;HTTP;TCP;Custom
	Type string `json:"type"`

	// Command is the command to run (for Command type)
	Command string `json:"command,omitempty"`

	// URL is the URL to check (for HTTP type)
	URL string `json:"url,omitempty"`

	// Port is the port to check (for TCP type)
	Port int32 `json:"port,omitempty"`

	// Timeout specifies the timeout for the check
	// +kubebuilder:default="30s"
	Timeout string `json:"timeout,omitempty"`

	// Retries specifies the number of retries
	// +kubebuilder:default=3
	Retries int32 `json:"retries,omitempty"`

	// Required indicates if this check is required for the update to proceed
	Required bool `json:"required,omitempty"`
}

// MaintenanceWindow specifies when updates can be performed
type MaintenanceWindow struct {
	// StartTime is the start time of the maintenance window (HH:MM format)
	StartTime string `json:"startTime"`

	// EndTime is the end time of the maintenance window (HH:MM format)
	EndTime string `json:"endTime"`

	// DaysOfWeek specifies which days of the week the window applies to
	DaysOfWeek []string `json:"daysOfWeek"`

	// Timezone specifies the timezone for the maintenance window
	// +kubebuilder:default="UTC"
	Timezone string `json:"timezone,omitempty"`
}

// NotificationConfig specifies how to send notifications
type NotificationConfig struct {
	// WebhookURL is the webhook URL for notifications
	WebhookURL string `json:"webhookURL,omitempty"`

	// EmailAddresses are email addresses to notify
	EmailAddresses []string `json:"emailAddresses,omitempty"`

	// SlackChannel is the Slack channel to notify
	SlackChannel string `json:"slackChannel,omitempty"`

	// NotifyOnStart indicates if to notify when updates start
	NotifyOnStart bool `json:"notifyOnStart,omitempty"`

	// NotifyOnSuccess indicates if to notify when updates succeed
	NotifyOnSuccess bool `json:"notifyOnSuccess,omitempty"`

	// NotifyOnFailure indicates if to notify when updates fail
	NotifyOnFailure bool `json:"notifyOnFailure,omitempty"`

	// NotifyOnRollback indicates if to notify when rollbacks occur
	NotifyOnRollback bool `json:"notifyOnRollback,omitempty"`
}

// HealthCheck specifies how to check component health
type HealthCheck struct {
	// Type is the type of health check
	// +kubebuilder:validation:Enum=HTTP;TCP;Command;Custom
	Type string `json:"type"`

	// Path is the path for HTTP health checks
	Path string `json:"path,omitempty"`

	// Port is the port for TCP health checks
	Port int32 `json:"port,omitempty"`

	// Command is the command for command health checks
	Command string `json:"command,omitempty"`

	// Interval is the interval between health checks
	// +kubebuilder:default="30s"
	Interval string `json:"interval,omitempty"`

	// Timeout is the timeout for health checks
	// +kubebuilder:default="10s"
	Timeout string `json:"timeout,omitempty"`

	// Retries is the number of retries before marking as unhealthy
	// +kubebuilder:default=3
	Retries int32 `json:"retries,omitempty"`
}

// KubeSystemUpdateStatus defines the observed state of KubeSystemUpdate
type KubeSystemUpdateStatus struct {
	// Phase represents the current phase of the update
	// +kubebuilder:validation:Enum=Pending;Validating;Updating;Completed;Failed;RollingBack;RolledBack
	Phase string `json:"phase,omitempty"`

	// Message provides additional information about the current state
	Message string `json:"message,omitempty"`

	// LastUpdated is the timestamp of the last status update
	LastUpdated metav1.Time `json:"lastUpdated,omitempty"`

	// StartTime is when the update started
	StartTime *metav1.Time `json:"startTime,omitempty"`

	// EndTime is when the update completed
	EndTime *metav1.Time `json:"endTime,omitempty"`

	// ComponentStatuses tracks the status of each component
	ComponentStatuses []ComponentStatus `json:"componentStatuses,omitempty"`

	// Conditions represent the latest available observations
	Conditions []metav1.Condition `json:"conditions,omitempty"`

	// RollbackInfo contains information about rollback operations
	RollbackInfo *RollbackInfo `json:"rollbackInfo,omitempty"`

	// AuditResults contains audit information
	AuditResults *AuditResults `json:"auditResults,omitempty"`

	// UpdateHistory tracks the update history
	UpdateHistory []UpdateRecord `json:"updateHistory,omitempty"`
}

// ComponentStatus tracks the status of a single component
type ComponentStatus struct {
	// Name is the name of the component
	Name string `json:"name"`

	// Phase is the current phase of the component update
	Phase string `json:"phase,omitempty"`

	// Message provides additional information
	Message string `json:"message,omitempty"`

	// LastUpdated is when this status was last updated
	LastUpdated metav1.Time `json:"lastUpdated,omitempty"`

	// HealthStatus indicates the health of the component
	HealthStatus string `json:"healthStatus,omitempty"`

	// RollbackRequired indicates if rollback is required
	RollbackRequired bool `json:"rollbackRequired,omitempty"`

	// DependenciesSatisfied indicates if dependencies are satisfied
	DependenciesSatisfied bool `json:"dependenciesSatisfied,omitempty"`
}

// RollbackInfo contains information about rollback operations
type RollbackInfo struct {
	// Required indicates if rollback is required
	Required bool `json:"required,omitempty"`

	// Reason provides the reason for rollback
	Reason string `json:"reason,omitempty"`

	// StartTime is when rollback started
	StartTime *metav1.Time `json:"startTime,omitempty"`

	// EndTime is when rollback completed
	EndTime *metav1.Time `json:"endTime,omitempty"`

	// RolledBackComponents lists components that were rolled back
	RolledBackComponents []string `json:"rolledBackComponents,omitempty"`

	// RollbackStrategy is the strategy used for rollback
	RollbackStrategy string `json:"rollbackStrategy,omitempty"`
}

//+kubebuilder:object:root=true
//+kubebuilder:subresource:status
//+kubebuilder:resource:scope=Cluster
//+kubebuilder:printcolumn:name="Phase",type="string",JSONPath=".status.phase"
//+kubebuilder:printcolumn:name="Components",type="integer",JSONPath=".spec.targetComponents.length()"
//+kubebuilder:printcolumn:name="Age",type="date",JSONPath=".metadata.creationTimestamp"

// KubeSystemUpdate is the Schema for the kubesystemupdates API
type KubeSystemUpdate struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   KubeSystemUpdateSpec   `json:"spec,omitempty"`
	Status KubeSystemUpdateStatus `json:"status,omitempty"`
}

//+kubebuilder:object:root=true

// KubeSystemUpdateList contains a list of KubeSystemUpdate
type KubeSystemUpdateList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []KubeSystemUpdate `json:"items"`
}

func init() {
	SchemeBuilder.Register(&KubeSystemUpdate{}, &KubeSystemUpdateList{})
}
