package rollback

import (
	"context"
	"fmt"
	"time"

	"k8s.io/apimachinery/pkg/api/errors"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/runtime"
	"k8s.io/apimachinery/pkg/types"
	"k8s.io/client-go/kubernetes"
	"k8s.io/client-go/rest"
	"k8s.io/klog/v2"
	"sigs.k8s.io/controller-runtime/pkg/client"

	nixv1alpha1 "github.com/blind3dd/flightop/api/v1alpha1"
)

// Manager handles zero-downtime rollback operations
type Manager struct {
	client            client.Client
	kubeClient        kubernetes.Interface
	timeout           time.Duration
	maxConcurrent     int
	rollbackStrategies map[string]RollbackStrategy
}

// RollbackStrategy defines how to perform rollbacks
type RollbackStrategy interface {
	// Rollback performs the rollback operation
	Rollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent, currentVersion, targetVersion string) error
	
	// CanRollback checks if rollback is possible
	CanRollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) (bool, error)
	
	// GetRollbackTime estimates rollback time
	GetRollbackTime(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) time.Duration
}

// NewManager creates a new rollback manager
func NewManager(c client.Client, timeout time.Duration, maxConcurrent int) *Manager {
	config, err := rest.InClusterConfig()
	if err != nil {
		klog.Fatalf("Failed to get in-cluster config: %v", err)
	}
	
	kubeClient, err := kubernetes.NewForConfig(config)
	if err != nil {
		klog.Fatalf("Failed to create kubernetes client: %v", err)
	}

	manager := &Manager{
		client:         c,
		kubeClient:     kubeClient,
		timeout:        timeout,
		maxConcurrent:  maxConcurrent,
		rollbackStrategies: make(map[string]RollbackStrategy),
	}

	// Register default rollback strategies
	manager.registerDefaultStrategies()

	return manager
}

// registerDefaultStrategies registers default rollback strategies
func (m *Manager) registerDefaultStrategies() {
	m.rollbackStrategies["RollingUpdate"] = &RollingUpdateStrategy{
		client:  m.client,
		kubeClient: m.kubeClient,
		timeout: m.timeout,
	}
	
	m.rollbackStrategies["BlueGreen"] = &BlueGreenStrategy{
		client:  m.client,
		kubeClient: m.kubeClient,
		timeout: m.timeout,
	}
	
	m.rollbackStrategies["Canary"] = &CanaryStrategy{
		client:  m.client,
		kubeClient: m.kubeClient,
		timeout: m.timeout,
	}
}

// RollbackComponent performs rollback for a single component
func (m *Manager) RollbackComponent(ctx context.Context, component *nixv1alpha1.KubeSystemComponent, currentVersion, targetVersion string) error {
	klog.Infof("Starting rollback for component %s from %s to %s", component.Name, currentVersion, targetVersion)

	// Get rollback strategy
	strategy, exists := m.rollbackStrategies[component.RollbackStrategy]
	if !exists {
		strategy = m.rollbackStrategies["RollingUpdate"] // Default strategy
	}

	// Check if rollback is possible
	canRollback, err := strategy.CanRollback(ctx, component)
	if err != nil {
		return fmt.Errorf("failed to check rollback possibility: %w", err)
	}

	if !canRollback {
		return fmt.Errorf("rollback not possible for component %s", component.Name)
	}

	// Perform rollback with timeout
	rollbackCtx, cancel := context.WithTimeout(ctx, m.timeout)
	defer cancel()

	// Create rollback channel for monitoring
	rollbackChan := make(chan error, 1)
	go func() {
		rollbackChan <- strategy.Rollback(rollbackCtx, component, currentVersion, targetVersion)
	}()

	// Wait for rollback completion or timeout
	select {
	case err := <-rollbackChan:
		if err != nil {
			klog.Errorf("Rollback failed for component %s: %v", component.Name, err)
			return fmt.Errorf("rollback failed: %w", err)
		}
		klog.Infof("Rollback completed successfully for component %s", component.Name)
		return nil
	case <-rollbackCtx.Done():
		return fmt.Errorf("rollback timeout for component %s", component.Name)
	}
}

// RollbackUpdate performs rollback for an entire update operation
func (m *Manager) RollbackUpdate(ctx context.Context, update *nixv1alpha1.KubeSystemUpdate) error {
	klog.Infof("Starting rollback for update %s", update.Name)

	// Update status to rolling back
	update.Status.Phase = "RollingBack"
	update.Status.RollbackInfo = &nixv1alpha1.RollbackInfo{
		Required: true,
		StartTime: &metav1.Time{Time: time.Now()},
		RollbackStrategy: "RollingUpdate",
	}

	if err := m.client.Status().Update(ctx, update); err != nil {
		klog.Errorf("Failed to update status: %v", err)
	}

	// Rollback components in reverse order of priority
	components := make([]nixv1alpha1.KubeSystemComponent, len(update.Spec.TargetComponents))
	copy(components, update.Spec.TargetComponents)

	// Sort by priority (highest first for rollback)
	for i := 0; i < len(components); i++ {
		for j := i + 1; j < len(components); j++ {
			if components[i].UpdatePriority < components[j].UpdatePriority {
				components[i], components[j] = components[j], components[i]
			}
		}
	}

	// Perform rollbacks with concurrency control
	semaphore := make(chan struct{}, m.maxConcurrent)
	rollbackErrors := make(chan error, len(components))

	for _, component := range components {
		go func(comp nixv1alpha1.KubeSystemComponent) {
			semaphore <- struct{}{} // Acquire
			defer func() { <-semaphore }() // Release

			// Find current version from component status
			var currentVersion string
			for _, status := range update.Status.ComponentStatuses {
				if status.Name == comp.Name {
					// Extract version from status or use default
					currentVersion = "previous"
					break
				}
			}

			err := m.RollbackComponent(ctx, &comp, currentVersion, "previous")
			rollbackErrors <- err
		}(component)
	}

	// Collect rollback results
	var rollbackErrorsList []error
	var rolledBackComponents []string

	for i := 0; i < len(components); i++ {
		err := <-rollbackErrors
		if err != nil {
			rollbackErrorsList = append(rollbackErrorsList, err)
			klog.Errorf("Component rollback failed: %v", err)
		} else {
			rolledBackComponents = append(rolledBackComponents, components[i].Name)
		}
	}

	// Update final status
	update.Status.RollbackInfo.EndTime = &metav1.Time{Time: time.Now()}
	update.Status.RollbackInfo.RolledBackComponents = rolledBackComponents

	if len(rollbackErrorsList) == 0 {
		update.Status.Phase = "RolledBack"
		update.Status.Message = "Rollback completed successfully"
		klog.Infof("Rollback completed successfully for update %s", update.Name)
	} else {
		update.Status.Phase = "Failed"
		update.Status.Message = fmt.Sprintf("Rollback completed with %d errors", len(rollbackErrorsList))
		klog.Errorf("Rollback completed with errors for update %s: %v", update.Name, rollbackErrorsList)
	}

	if err := m.client.Status().Update(ctx, update); err != nil {
		klog.Errorf("Failed to update final status: %v", err)
	}

	if len(rollbackErrorsList) > 0 {
		return fmt.Errorf("rollback completed with %d errors", len(rollbackErrorsList))
	}

	return nil
}

// ValidateRollbackCapability checks if rollback is possible for an update
func (m *Manager) ValidateRollbackCapability(ctx context.Context, update *nixv1alpha1.KubeSystemUpdate) (bool, []string, error) {
	var issues []string
	allCanRollback := true

	for _, component := range update.Spec.TargetComponents {
		strategy, exists := m.rollbackStrategies[component.RollbackStrategy]
		if !exists {
			strategy = m.rollbackStrategies["RollingUpdate"]
		}

		canRollback, err := strategy.CanRollback(ctx, &component)
		if err != nil {
			issues = append(issues, fmt.Sprintf("Component %s: %v", component.Name, err))
			allCanRollback = false
		} else if !canRollback {
			issues = append(issues, fmt.Sprintf("Component %s: rollback not supported", component.Name))
			allCanRollback = false
		}
	}

	return allCanRollback, issues, nil
}

// GetRollbackEstimate provides time estimates for rollback operations
func (m *Manager) GetRollbackEstimate(ctx context.Context, update *nixv1alpha1.KubeSystemUpdate) (time.Duration, error) {
	var totalTime time.Duration

	for _, component := range update.Spec.TargetComponents {
		strategy, exists := m.rollbackStrategies[component.RollbackStrategy]
		if !exists {
			strategy = m.rollbackStrategies["RollingUpdate"]
		}

		componentTime := strategy.GetRollbackTime(ctx, &component)
		totalTime += componentTime
	}

	return totalTime, nil
}

// RegisterStrategy registers a custom rollback strategy
func (m *Manager) RegisterStrategy(name string, strategy RollbackStrategy) {
	m.rollbackStrategies[name] = strategy
	klog.Infof("Registered rollback strategy: %s", name)
}
