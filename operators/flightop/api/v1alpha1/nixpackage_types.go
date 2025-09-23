package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// NixPackageSpec defines the desired state of NixPackage
type NixPackageSpec struct {
	// PackageName is the name of the Nix package to install
	// +kubebuilder:validation:Required
	PackageName string `json:"packageName"`

	// Channel specifies the Nix channel to use
	// +kubebuilder:default="nixpkgs-unstable"
	// +kubebuilder:validation:Enum=nixpkgs-unstable;nixpkgs-23.11;nixpkgs-23.05;nixos-23.11;nixos-23.05
	Channel string `json:"channel,omitempty"`

	// UseFlakes indicates whether to use Nix flakes
	// +kubebuilder:default=true
	UseFlakes bool `json:"useFlakes,omitempty"`

	// SecurityAudit enables security auditing for the package
	// +kubebuilder:default=true
	SecurityAudit bool `json:"securityAudit,omitempty"`

	// RollbackEnabled enables automatic rollback on failure
	// +kubebuilder:default=true
	RollbackEnabled bool `json:"rollbackEnabled,omitempty"`

	// SecurityThreshold sets the minimum security score (0-10)
	// +kubebuilder:default=7.0
	// +kubebuilder:validation:Minimum=0
	// +kubebuilder:validation:Maximum=10
	SecurityThreshold float64 `json:"securityThreshold,omitempty"`

	// TargetNodes specifies which nodes to install the package on
	// If empty, installs on all nodes
	TargetNodes []string `json:"targetNodes,omitempty"`

	// UpdateStrategy defines how to update the package
	// +kubebuilder:default="RollingUpdate"
	// +kubebuilder:validation:Enum=RollingUpdate;Recreate;BlueGreen
	UpdateStrategy string `json:"updateStrategy,omitempty"`

	// MaxUnavailable specifies the maximum number of nodes that can be unavailable during update
	// +kubebuilder:default="25%"
	MaxUnavailable string `json:"maxUnavailable,omitempty"`

	// MaxSurge specifies the maximum number of nodes that can be created above the desired number
	// +kubebuilder:default="25%"
	MaxSurge string `json:"maxSurge,omitempty"`

	// PreUpdateHook specifies a command to run before updating
	PreUpdateHook string `json:"preUpdateHook,omitempty"`

	// PostUpdateHook specifies a command to run after updating
	PostUpdateHook string `json:"postUpdateHook,omitempty"`

	// VerificationCommand specifies a command to verify the update
	VerificationCommand string `json:"verificationCommand,omitempty"`

	// RollbackTimeout specifies the timeout for rollback operations
	// +kubebuilder:default="10m"
	RollbackTimeout string `json:"rollbackTimeout,omitempty"`
}

// NixPackageStatus defines the observed state of NixPackage
type NixPackageStatus struct {
	// Phase represents the current phase of the package installation
	// +kubebuilder:validation:Enum=Pending;Installing;Installed;Failed;RollingBack;RolledBack
	Phase string `json:"phase,omitempty"`

	// Message provides additional information about the current state
	Message string `json:"message,omitempty"`

	// LastUpdated is the timestamp of the last status update
	LastUpdated metav1.Time `json:"lastUpdated,omitempty"`

	// SecurityScore is the security score of the package (0-10)
	SecurityScore float64 `json:"securityScore,omitempty"`

	// InstalledNodes lists the nodes where the package is installed
	InstalledNodes []string `json:"installedNodes,omitempty"`

	// FailedNodes lists the nodes where installation failed
	FailedNodes []string `json:"failedNodes,omitempty"`

	// RollbackNodes lists the nodes that were rolled back
	RollbackNodes []string `json:"rollbackNodes,omitempty"`

	// Conditions represent the latest available observations of the package state
	Conditions []metav1.Condition `json:"conditions,omitempty"`

	// AuditResults contains the latest audit results
	AuditResults AuditResults `json:"auditResults,omitempty"`

	// UpdateHistory tracks the update history
	UpdateHistory []UpdateRecord `json:"updateHistory,omitempty"`
}

// AuditResults contains comprehensive audit information
type AuditResults struct {
	// LastAuditTime is when the last audit was performed
	LastAuditTime metav1.Time `json:"lastAuditTime,omitempty"`

	// SecurityScore is the overall security score
	SecurityScore float64 `json:"securityScore,omitempty"`

	// Vulnerabilities lists any known vulnerabilities
	Vulnerabilities []Vulnerability `json:"vulnerabilities,omitempty"`

	// ComplianceStatus indicates compliance with security policies
	ComplianceStatus string `json:"complianceStatus,omitempty"`

	// Recommendations provides security recommendations
	Recommendations []string `json:"recommendations,omitempty"`
}

// Vulnerability represents a security vulnerability
type Vulnerability struct {
	// ID is the vulnerability identifier (e.g., CVE-2023-1234)
	ID string `json:"id"`

	// Severity is the severity level
	// +kubebuilder:validation:Enum=Critical;High;Medium;Low;Info
	Severity string `json:"severity"`

	// Description provides details about the vulnerability
	Description string `json:"description"`

	// CVSSScore is the CVSS score if available
	CVSSScore float64 `json:"cvssScore,omitempty"`

	// References contains links to more information
	References []string `json:"references,omitempty"`
}

// UpdateRecord tracks a single update operation
type UpdateRecord struct {
	// Timestamp is when the update was performed
	Timestamp metav1.Time `json:"timestamp"`

	// Version is the version that was installed
	Version string `json:"version"`

	// Strategy is the update strategy used
	Strategy string `json:"strategy"`

	// Success indicates if the update was successful
	Success bool `json:"success"`

	// Message provides additional details
	Message string `json:"message,omitempty"`

	// RollbackRequired indicates if rollback was required
	RollbackRequired bool `json:"rollbackRequired,omitempty"`
}

//+kubebuilder:object:root=true
//+kubebuilder:subresource:status
//+kubebuilder:resource:scope=Namespaced
//+kubebuilder:printcolumn:name="Phase",type="string",JSONPath=".status.phase"
//+kubebuilder:printcolumn:name="Security Score",type="number",JSONPath=".status.securityScore"
//+kubebuilder:printcolumn:name="Age",type="date",JSONPath=".metadata.creationTimestamp"

// NixPackage is the Schema for the nixpackages API
type NixPackage struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   NixPackageSpec   `json:"spec,omitempty"`
	Status NixPackageStatus `json:"status,omitempty"`
}

//+kubebuilder:object:root=true

// NixPackageList contains a list of NixPackage
type NixPackageList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []NixPackage `json:"items"`
}

func init() {
	SchemeBuilder.Register(&NixPackage{}, &NixPackageList{})
}
